import 'dart:async';
import 'dart:convert';
//import 'dart:io';
import 'dart:typed_data';
import 'package:cross_file/cross_file.dart';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../services/api_service.dart';

class VideoVoiceScreen extends StatefulWidget {
  const VideoVoiceScreen({super.key});

  @override
  State<VideoVoiceScreen> createState() => _VideoVoiceScreenState();
}

class BytesSource extends StreamAudioSource {
  final Uint8List _bytes;
  BytesSource(this._bytes) : super(tag: 'BytesSource');

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    start ??= 0;
    end ??= _bytes.length;
    return StreamAudioResponse(
      sourceLength: _bytes.length,
      contentLength: end - start,
      offset: start,
      contentType: 'audio/wav',
      stream: Stream.value(_bytes.sublist(start, end)),
    );
  }
}

class _VideoVoiceScreenState extends State<VideoVoiceScreen>
    with TickerProviderStateMixin {
  // ── Config ────────────────────────────────────────────
  String get _wsUrl {
    const queryParams = 'user_id=flutter_user&session_id=session_001';
    return '${ApiService.wsBaseUrl}/ws/video?$queryParams';
  }

  // ── Services ──────────────────────────────────────────
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  WebSocketChannel? _channel;
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];

  // ── Animation controllers ─────────────────────────────
  late AnimationController _pulseController;
  late AnimationController _typingController;
  late AnimationController _speakingController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _speakingAnimation;

  // ── State ─────────────────────────────────────────────
  bool _isRecording = false;
  bool _isProcessing = false;
  bool _isSpeaking = false;
  bool _videoEnabled = true;
  bool _cameraReady = false;

  String _userText = '';
  String _botText = '';
  String _displayedBotText = ''; // typewriter effect
  String _faceEmotion = '';
  String _audioEmotion = '';
  String? _error;
  bool _isCapturingFrame = false;

  // Chunk assembly
  int _expectedChunks = 0;
  int _receivedChunks = 0;
  final List<int> _audioBuffer = [];

  // Frame sending
  Timer? _frameTimer;

  // Typewriter
  Timer? _typewriterTimer;
  int _typewriterIndex = 0;

  // ── Lifecycle ─────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _initAnimations();
    _initCamera();
    _connect();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _typingController.dispose();
    _speakingController.dispose();
    _frameTimer?.cancel();
    _typewriterTimer?.cancel();
    _recorder.dispose();
    _player.dispose();
    _cameraController?.dispose();
    _channel?.sink.close();
    super.dispose();
  }

  // ── Animations ────────────────────────────────────────
  void _initAnimations() {
    // Pulse for mic button while recording
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Typing dots animation
    _typingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat();

    // Speaking wave animation for doctor
    _speakingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);
    _speakingAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _speakingController, curve: Curves.easeInOut),
    );
  }

  // ── Camera ────────────────────────────────────────────
  Future<void> _initCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) return;

      // prefer front camera
      final front = _cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => _cameras.first,
      );

      _cameraController = CameraController(
        front,
        ResolutionPreset.low, // low res = smaller frames to send
        enableAudio: false,
      );
      await _cameraController!.initialize();
      setState(() => _cameraReady = true);

      // Start sending frames every 2.5 seconds
      _startFrameTimer();
    } catch (e) {
      print('Camera init error: $e');
    }
  }

  void _startFrameTimer() {
    _frameTimer = Timer.periodic(const Duration(milliseconds: 4000), (_) {
      if (_videoEnabled && _cameraReady && _channel != null) {
        _sendFrame();
      }
    });
  }

  Future<void> _sendFrame() async {
    if (_isCapturingFrame) return; // skip if previous capture still running
    _isCapturingFrame = true;
    try {
      final image = await _cameraController!.takePicture();
      final bytes = await image.readAsBytes();
      final b64 = base64Encode(bytes);
      _channel!.sink.add(jsonEncode({'type': 'frame', 'frame_b64': b64}));
    } catch (e) {
      print('Frame send error: $e');
    } finally {
      _isCapturingFrame = false;
    }
  }

  void _toggleVideo() {
    setState(() => _videoEnabled = !_videoEnabled);
    if (!_videoEnabled) {
      _frameTimer?.cancel();
    } else {
      _startFrameTimer();
    }
  }

  // ── WebSocket ─────────────────────────────────────────
  void _connect() {
    _channel = WebSocketChannel.connect(Uri.parse(_wsUrl));
    _channel!.stream.listen(
      _onMessage,
      onError: (e) => _setError('Connection error: $e'),
      onDone: () => _setError('Disconnected'),
    );
  }

  void _onMessage(dynamic message) async {
    if (message is String) {
      final data = jsonDecode(message);
      final type = data['type'] as String? ?? '';

      if (type == 'transcription') {
        setState(() {
          _userText = data['user_text'] ?? '';
          _isProcessing = true;
        });
      } else if (type == 'face') {
        setState(() {
          _faceEmotion = data['face_emotion'] ?? '';
        });
      } else if (type == 'response') {
        // Text arrives immediately — start showing it while TTS generates
        final botText = data['bot_text'] as String? ?? '';
        setState(() {
          _botText = botText;
          _displayedBotText = '';
          _isProcessing = false;
          _audioEmotion = data['audio_emotion'] ?? '';
        });
        _startTypewriter(botText);
      } else if (type == 'audio_ready') {
        // TTS is done — now expect this many audio chunks
        _expectedChunks = data['audio_chunks'] as int;
        _receivedChunks = 0;
        _audioBuffer.clear();
      }
    } else {
      // Binary audio chunk
      Uint8List bytes;
      if (message is Uint8List) {
        bytes = message;
      } else {
        bytes = Uint8List.fromList((message as List).cast<int>());
      }
      _audioBuffer.addAll(bytes);
      _receivedChunks++;

      if (_receivedChunks == _expectedChunks) {
        _playResponse(Uint8List.fromList(_audioBuffer));
      }
    }
  }

  // ── Typewriter effect ─────────────────────────────────
  void _startTypewriter(String text) {
    _typewriterTimer?.cancel();
    _typewriterIndex = 0;
    _typewriterTimer = Timer.periodic(const Duration(milliseconds: 28), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_typewriterIndex < text.length) {
        setState(() {
          _displayedBotText = text.substring(0, _typewriterIndex + 1);
          _typewriterIndex++;
        });
      } else {
        t.cancel();
      }
    });
  }

  // ── Recording ─────────────────────────────────────────
  Future<void> _startRecording() async {
    if (_isProcessing || _isSpeaking) return;
    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      _setError('Microphone permission denied');
      return;
    }

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc, // ← web only supports aacLc
        sampleRate: 16000,
        numChannels: 1,
        bitRate: 128000,
      ),
      path: 'recording.aac',
    );

    if (!mounted) return;
    setState(() {
      _isRecording = true;
      _error = null;
      _userText = '';
      _botText = '';
      _displayedBotText = '';
    });
  }

  Future<void> _stopAndSend() async {
    final path = await _recorder.stop();
    setState(() => _isRecording = false);
    if (path == null) return;

    Uint8List bytes;
    try {
      // On web, path is a blob URL — XFile handles it correctly
      bytes = await XFile(path).readAsBytes();
    } catch (e) {
      _setError('Could not read audio: $e');
      return;
    }

    if (bytes.length < 5000) {
      _setError('Too short — hold longer');
      return;
    }

    if (!mounted) return;
    setState(() => _isProcessing = true);
    _channel!.sink.add(bytes);
  }

  // ── Playback ──────────────────────────────────────────
  Future<void> _playResponse(Uint8List wavBytes) async {
    if (!mounted) return;
    setState(() => _isSpeaking = true);
    try {
      // Use BytesSource — pure in-memory, no path_provider needed
      await _player.setAudioSource(BytesSource(wavBytes));
      await _player.play();
      await _player.processingStateStream.firstWhere(
        (s) => s == ProcessingState.completed || s == ProcessingState.idle,
      );
    } catch (e) {
      // Audio failed — text is already showing, just continue silently
      print('Audio playback error: $e');
    } finally {
      if (mounted) setState(() => _isSpeaking = false);
    }
  }

  // ── Helpers ───────────────────────────────────────────
  void _setError(String msg) {
    if (!mounted) return;
    setState(() => _error = msg);
  }

  String get _statusText {
    if (_isRecording) return 'Listening...';
    if (_isProcessing) return 'Thinking...';
    if (_isSpeaking) return 'Speaking...';
    return 'Hold to speak';
  }

  // ── UI ────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F4FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF5D4BFF),
        foregroundColor: Colors.white,
        title: const Text('PsyFi Video'),
        actions: [
          IconButton(
            icon: Icon(_videoEnabled ? Icons.videocam : Icons.videocam_off),
            tooltip: _videoEnabled ? 'Turn off camera' : 'Turn on camera',
            onPressed: _toggleVideo,
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.maxWidth;
          final availableHeight = constraints.maxHeight;
          final contentWidth = availableWidth > 780 ? 760.0 : availableWidth;
          final contentHeight = availableHeight > 860 ? 860.0 : availableHeight;

          return Center(
            child: SizedBox(
              width: contentWidth,
              height: contentHeight,
              child: Column(
                children: [
                  Expanded(
                    flex: 2,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF6C63FF), Color(0xFF8B7BFF)],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                      child: SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: const [
                                        Text(
                                          'Video Therapy',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        SizedBox(height: 6),
                                        Text(
                                          'Speak freely and let PsyFi guide you.',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  _buildCameraPreview(),
                                ],
                              ),
                              const SizedBox(height: 14),
                              _buildDoctorPanel(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 6,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(30),
                        ),
                        boxShadow: [
                          BoxShadow(color: Colors.black12, blurRadius: 18),
                        ],
                      ),
                      child: SafeArea(
                        top: false,
                        child: LayoutBuilder(
                          builder: (context, innerConstraints) {
                            return SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: innerConstraints.maxHeight,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 16,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Container(
                                        width: 48,
                                        height: 4,
                                        decoration: BoxDecoration(
                                          color: Colors.grey[300],
                                          borderRadius: BorderRadius.circular(
                                            2,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      _buildTranscript(),
                                      if (_error != null) ...[
                                        const SizedBox(height: 12),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          child: Text(
                                            _error!,
                                            style: const TextStyle(
                                              color: Colors.red,
                                              fontSize: 13,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 18),
                                      _buildMicSection(),
                                      const SizedBox(height: 18),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Doctor panel ──────────────────────────────────────
  Widget _buildDoctorPanel() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(30),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: Column(
        children: [
          _buildSpeechBubble(),
          const SizedBox(height: 14),
          SizedBox(
            height: 130,
            child: Center(
              child: AnimatedBuilder(
                animation: _speakingAnimation,
                builder: (_, child) {
                  return Transform.scale(
                    scale: _isSpeaking ? _speakingAnimation.value : 1.0,
                    child: child,
                  );
                },
                child: Image.asset(
                  'assets/images/doctor.png',
                  height: 120,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_faceEmotion.isNotEmpty && _videoEnabled)
                _buildEmotionBadge(),
              if (_audioEmotion.isNotEmpty) _buildAudioEmotionBadge(),
            ],
          ),
        ],
      ),
    );
  }

  // ── Speech bubble ─────────────────────────────────────
  Widget _buildSpeechBubble() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PsyFi says',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF6C63FF),
            ),
          ),
          const SizedBox(height: 10),
          _isProcessing
              ? _buildThinkingDots()
              : Text(
                  _displayedBotText.isEmpty
                      ? 'Hello! How are you feeling today?'
                      : _displayedBotText,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.6,
                    color: Color(0xFF222222),
                  ),
                ),
        ],
      ),
    );
  }

  // ── Thinking dots ─────────────────────────────────────
  Widget _buildThinkingDots() {
    return AnimatedBuilder(
      animation: _typingController,
      builder: (_, __) {
        final v = _typingController.value;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final delay = i / 3;
            final opacity = ((v - delay) % 1.0).abs() < 0.4 ? 1.0 : 0.3;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Opacity(
                opacity: opacity,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF6C63FF),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }

  // ── Camera preview ────────────────────────────────────
  Widget _buildCameraPreview() {
    return Container(
      width: 84,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.55), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: 3 / 4,
          child: _cameraReady && _cameraController != null
              ? CameraPreview(_cameraController!)
              : Container(
                  color: Colors.white24,
                  child: const Center(
                    child: Icon(
                      Icons.videocam_off,
                      size: 24,
                      color: Colors.white70,
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  // ── Emotion badge ─────────────────────────────────────
  Widget _buildEmotionBadge() {
    final Map<String, Color> emotionColors = {
      'sadness': const Color(0xFF5B8DD9),
      'anxiety_fear': const Color(0xFF9B59B6),
      'anger': const Color(0xFFE74C3C),
      'shame_guilt': const Color(0xFFE67E22),
      'joy_contentment': const Color(0xFF27AE60),
      'love_care': const Color(0xFFE91E8C),
      'neutral': const Color(0xFF95A5A6),
    };

    final color = emotionColors[_faceEmotion] ?? const Color(0xFF6C63FF);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        border: Border.all(color: color, width: 1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.face, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            _faceEmotion.replaceAll('_', ' '),
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAudioEmotionBadge() {
    final Map<String, Color> emotionColors = {
      'sadness': const Color(0xFF5B8DD9),
      'anxiety_fear': const Color(0xFF9B59B6),
      'anger': const Color(0xFFE74C3C),
      'joy_contentment': const Color(0xFF27AE60),
      'neutral': const Color(0xFF95A5A6),
      'shame_guilt': const Color(0xFFE67E22),
    };

    final color = emotionColors[_audioEmotion] ?? const Color(0xFF6C63FF);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        border: Border.all(color: color, width: 1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.graphic_eq, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            'voice: ${_audioEmotion.replaceAll('_', ' ')}',
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ── Transcript panel ──────────────────────────────────
  Widget _buildTranscript() {
    final transcriptWidget = _userText.isEmpty && _botText.isEmpty
        ? Padding(
            padding: const EdgeInsets.only(top: 28),
            child: Text(
              'Your conversation will appear here once you start speaking.',
              style: TextStyle(
                color: Colors.grey[500],
                fontSize: 14,
                height: 1.6,
              ),
              textAlign: TextAlign.center,
            ),
          )
        : ListView(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              if (_userText.isNotEmpty) _bubble(_userText, isUser: true),
              if (_userText.isNotEmpty && _botText.isNotEmpty)
                const SizedBox(height: 10),
              if (_botText.isNotEmpty)
                _bubble(_displayedBotText, isUser: false),
            ],
          );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F3FF),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Session transcript',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          transcriptWidget,
        ],
      ),
    );
  }

  Widget _bubble(String text, {required bool isUser}) {
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.72,
        ),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF6C63FF) : const Color(0xFFF7F4FF),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isUser ? 20 : 6),
            bottomRight: Radius.circular(isUser ? 6 : 20),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Text(
          text,
          style: TextStyle(
            color: isUser ? Colors.white : const Color(0xFF2D2D2D),
            fontSize: 14,
            height: 1.5,
          ),
        ),
      ),
    );
  }

  // ── Mic section ───────────────────────────────────────
  Widget _buildMicSection() {
    return Column(
      children: [
        Text(
          _statusText,
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onLongPressStart: (_) => _startRecording(),
          onLongPressEnd: (_) => _stopAndSend(),
          onTap: () {
            if (_isRecording) {
              _stopAndSend();
            } else {
              _startRecording();
            }
          },
          child: AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (_, child) {
              return Transform.scale(
                scale: _isRecording ? _pulseAnimation.value : 1.0,
                child: child,
              );
            },
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: _isRecording
                      ? [Colors.red.shade700, Colors.red.shade500]
                      : _isProcessing || _isSpeaking
                      ? [Colors.orange.shade700, Colors.orange.shade500]
                      : const [Color(0xFF6C63FF), Color(0xFF8B7BFF)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.18),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Icon(
                _isRecording
                    ? Icons.stop
                    : _isProcessing
                    ? Icons.hourglass_top
                    : _isSpeaking
                    ? Icons.volume_up
                    : Icons.mic_none,
                color: Colors.white,
                size: 40,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Hold to record voice',
          style: TextStyle(fontSize: 13, color: Color(0xFF7A7A8D)),
        ),
      ],
    );
  }
}
