import 'package:flutter/material.dart';
import '../models/message_model.dart';
import '../services/api_service.dart';

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ChatProvider extends ChangeNotifier {
  static const String _prefsSessionIdKey = 'last_session_id';

  List<Message> _messages = [];
  String? _sessionId;
  bool _isLoading = false;
  bool _isLoadingHistory = false;
  bool _isEscalated = false;
  String? _error;
  Map<String, dynamic>? _lastPredictions;

  List<Message> get messages => _messages;
  String? get sessionId => _sessionId;
  bool get isLoading => _isLoading;
  bool get isLoadingHistory => _isLoadingHistory;
  bool get isEscalated => _isEscalated;
  String? get error => _error;
  Map<String, dynamic>? get lastPredictions => _lastPredictions;

  ChatProvider() {
    _loadStoredSession();
  }

  // ── Load stored session and history ───────────────────────────────────
  Future<void> _loadStoredSession() async {
    final prefs = await SharedPreferences.getInstance();
    final storedSessionId = prefs.getString(_prefsSessionIdKey);
    if (storedSessionId != null && storedSessionId.isNotEmpty) {
      _sessionId = storedSessionId;
      await _loadChatHistory();
    }
  }

  Future<void> _loadChatHistory() async {
    if (_sessionId == null) return;

    _isLoadingHistory = true;
    notifyListeners();

    try {
      final historyData = await ApiService.getHistory(_sessionId!);
      _messages = historyData.map((data) => Message.fromJson(data)).toList();
    } catch (e) {
      // Silently fail if history can't be loaded
      // User can still start a new conversation
    }

    _isLoadingHistory = false;
    notifyListeners();
  }

  Future<void> sendVoiceMessage({
    required String filePath,
    required String userId,
  }) async {
    _error = null;
    _isLoading = true;
    notifyListeners();

    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiService.baseUrl}/voice-chat'),
      );

      request.fields['user_id'] = userId;
      if (_sessionId != null) {
        request.fields['session_id'] = _sessionId!;
      }

      request.files.add(await http.MultipartFile.fromPath('file', filePath));

      var response = await request.send();
      var respStr = await response.stream.bytesToString();

      final data = jsonDecode(respStr);

      // Save session
      _sessionId = data['session_id'];
      await _storeSessionId(_sessionId);

      // Add USER message (transcribed)
      _messages.add(
        Message(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          content: data['transcription'],
          role: 'user',
          timestamp: DateTime.now(),
        ),
      );

      // Escalation check
      _isEscalated = data['escalated'] ?? false;

      // Add BOT message
      _messages.add(
        Message(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          content: data['response'],
          role: 'bot',
          timestamp: DateTime.now(),
        ),
      );
    } catch (e) {
      _error = 'Voice message failed. Please try again.';
    }

    _isLoading = false;
    notifyListeners();
  }

  // ── Send Message ────────────────────────────────────────────────────
  Future<void> sendMessage({
    required String message,
    required String userId,
  }) async {
    _error = null;

    // Add user message immediately
    _messages.add(
      Message(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        content: message,
        role: 'user',
        timestamp: DateTime.now(),
      ),
    );
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiService.sendMessage(
        message: message,
        userId: userId,
        sessionId: _sessionId,
      );

      // Save session ID
      _sessionId = response['session_id'];
      await _storeSessionId(_sessionId);

      // Save predictions for mood tracking
      _lastPredictions = response['predictions'];

      // Check if escalated
      _isEscalated = response['escalated'] ?? false;

      // Add bot response
      _messages.add(
        Message(
          id:
              response['response_id'] ??
              DateTime.now().millisecondsSinceEpoch.toString(),
          content: response['response'],
          role: 'bot',
          timestamp: DateTime.now(),
          predictions: response['predictions'],
          rules: response['rules'],
          escalated: response['escalated'],
        ),
      );
    } catch (e) {
      _error = 'Failed to send message. Please check your connection.';
      // Remove user message on error
      _messages.removeLast();
    }

    _isLoading = false;
    notifyListeners();
  }

  // ── Submit Feedback ─────────────────────────────────────────────────
  Future<void> submitFeedback({
    required String responseId,
    required String userId,
    required String userMessage,
    required String botResponse,
    required int feedback,
  }) async {
    try {
      await ApiService.submitFeedback(
        responseId: responseId,
        sessionId: _sessionId ?? '',
        userId: userId,
        message: userMessage,
        response: botResponse,
        feedback: feedback,
      );
    } catch (e) {
      // Silently fail — feedback is not critical
    }
  }

  // ── Store/Clear Session ID ────────────────────────────────────────────
  Future<void> _storeSessionId(String? sessionId) async {
    final prefs = await SharedPreferences.getInstance();
    if (sessionId != null) {
      await prefs.setString(_prefsSessionIdKey, sessionId);
    } else {
      await prefs.remove(_prefsSessionIdKey);
    }
  }

  Future<void> _clearStoredSessionId() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsSessionIdKey);
  }

  // ── Clear Chat ───────────────────────────────────────────────────────
  Future<void> clearChat() async {
    _messages = [];
    _sessionId = null;
    _isEscalated = false;
    _error = null;
    await _clearStoredSessionId();
    notifyListeners();
  }
}
