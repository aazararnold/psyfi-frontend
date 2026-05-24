import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../models/message_model.dart';
import '../utils/theme.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    // Scroll to bottom when messages change
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ChatProvider>().addListener(_scrollToBottomIfNeeded);
    });
  }

  @override
  void dispose() {
    context.read<ChatProvider>().removeListener(_scrollToBottomIfNeeded);
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottomIfNeeded() {
    final chat = context.read<ChatProvider>();
    if (!chat.isLoadingHistory && chat.messages.isNotEmpty) {
      _scrollToBottom();
    }
  }

  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;

    final auth = context.read<AuthProvider>();
    final chat = context.read<ChatProvider>();

    _msgCtrl.clear();
    await chat.sendMessage(message: text, userId: auth.userId);
    _scrollToBottom();

    // Show crisis dialog if escalated
    if (chat.isEscalated && mounted) {
      _showCrisisDialog();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showCrisisDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: AppTheme.error.withOpacity(0.05),
        title: const Row(
          children: [
            Icon(Icons.emergency_rounded, color: AppTheme.error, size: 28),
            SizedBox(width: 8),
            Text(
              'Crisis Support',
              style: TextStyle(
                color: AppTheme.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'It sounds like you may be going through a very difficult time. '
              'Please reach out to a crisis helpline immediately.',
              style: TextStyle(height: 1.5),
            ),
            SizedBox(height: 16),
            Text('🆘 Emergency:    911 / 999 / 112'),
            SizedBox(height: 8),
            Text('📞 US:           988 (call or text)'),
            SizedBox(height: 8),
            Text('📞 UK:           116 123 (Samaritans)'),
            SizedBox(height: 8),
            Text('🌐 International: befrienders.org'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'I understand',
              style: TextStyle(color: AppTheme.error),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();

    // Scroll to bottom when history is loaded
    if (!chat.isLoadingHistory && chat.messages.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: AppTheme.primary,
              child: Icon(
                Icons.psychology_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            SizedBox(width: 8),
            Text('PsyFi'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'New conversation',
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Start New Chat?'),
                  content: const Text(
                    'This will clear the current conversation.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () {
                        chat.clearChat();
                        Navigator.pop(context);
                      },
                      child: const Text(
                        'Clear',
                        style: TextStyle(color: AppTheme.error),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Messages
          Expanded(
            child: chat.isLoadingHistory
                ? _buildLoadingState()
                : chat.messages.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.all(16),
                    itemCount: chat.messages.length + (chat.isLoading ? 1 : 0),
                    itemBuilder: (ctx, i) {
                      if (i == chat.messages.length) {
                        return _TypingIndicator();
                      }
                      return _MessageBubble(
                        message: chat.messages[i],
                        previousMessage: i > 0 ? chat.messages[i - 1] : null,
                      );
                    },
                  ),
          ),

          // Error
          if (chat.error != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: AppTheme.error.withOpacity(0.1),
              child: Text(
                chat.error!,
                style: const TextStyle(color: AppTheme.error, fontSize: 13),
              ),
            ),

          // Input
          _buildInput(chat),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(30),
            ),
            child: const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Loading your conversation...',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(30),
            ),
            child: const Icon(
              Icons.chat_bubble_outline_rounded,
              size: 48,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Start a conversation',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'Share how you\'re feeling today.\nI\'m here to listen and help.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textSecondary, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildInput(ChatProvider chat) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _msgCtrl,
              maxLines: 4,
              minLines: 1,
              decoration: InputDecoration(
                hintText: 'Share how you\'re feeling...',
                hintStyle: TextStyle(color: AppTheme.textSecondary),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: chat.isLoading ? null : _sendMessage,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: chat.isLoading
                    ? AppTheme.primary.withOpacity(0.5)
                    : AppTheme.primary,
                borderRadius: BorderRadius.circular(16),
              ),
              child: chat.isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.send_rounded, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Message Bubble ─────────────────────────────────────────────────────────
class _MessageBubble extends StatelessWidget {
  final Message message;
  final Message? previousMessage;

  const _MessageBubble({required this.message, this.previousMessage});

  bool get _showAvatar =>
      previousMessage == null || previousMessage!.role != message.role;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;

    return Padding(
      padding: EdgeInsets.only(top: _showAvatar ? 12 : 4, bottom: 2),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Bot avatar
          if (!isUser)
            _showAvatar
                ? Container(
                    width: 32,
                    height: 32,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.psychology_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  )
                : const SizedBox(width: 40),

          // Bubble
          Flexible(
            child: Column(
              crossAxisAlignment: isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.75,
                  ),
                  decoration: BoxDecoration(
                    color: isUser
                        ? AppTheme.primary
                        : Theme.of(context).cardColor,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(isUser ? 18 : 4),
                      bottomRight: Radius.circular(isUser ? 4 : 18),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    message.content,
                    style: TextStyle(
                      color: isUser ? Colors.white : null,
                      height: 1.4,
                    ),
                  ),
                ),

                // Risk indicator for bot messages
                if (!isUser && message.predictions != null)
                  _RiskIndicator(predictions: message.predictions!),

                // Feedback for bot messages
                if (!isUser && !message.isUser) _FeedbackRow(message: message),
              ],
            ),
          ),

          // User avatar
          if (isUser)
            _showAvatar
                ? Container(
                    width: 32,
                    height: 32,
                    margin: const EdgeInsets.only(left: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: AppTheme.primary,
                      size: 18,
                    ),
                  )
                : const SizedBox(width: 40),
        ],
      ),
    );
  }
}

// ── Risk Indicator ─────────────────────────────────────────────────────────
class _RiskIndicator extends StatelessWidget {
  final Map<String, dynamic> predictions;

  const _RiskIndicator({required this.predictions});

  @override
  Widget build(BuildContext context) {
    final riskScore = (predictions['risk_score'] as num?)?.toDouble() ?? 0.0;
    if (riskScore < 0.3) return const SizedBox.shrink();

    final color = AppTheme.getRiskColor(riskScore);
    final label = riskScore > 0.7
        ? 'High concern'
        : riskScore > 0.4
        ? 'Moderate concern'
        : 'Low concern';

    return Padding(
      padding: const EdgeInsets.only(top: 4, left: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, color: color, size: 8),
          const SizedBox(width: 4),
          Text(
            label,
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
}

// ── Feedback Row ───────────────────────────────────────────────────────────
class _FeedbackRow extends StatefulWidget {
  final Message message;
  const _FeedbackRow({required this.message});

  @override
  State<_FeedbackRow> createState() => _FeedbackRowState();
}

class _FeedbackRowState extends State<_FeedbackRow> {
  int? _feedback;

  @override
  Widget build(BuildContext context) {
    if (_feedback != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          _feedback == 1
              ? '👍 Thanks for your feedback!'
              : '👎 Thanks, we\'ll improve!',
          style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          iconSize: 16,
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.thumb_up_outlined),
          color: AppTheme.textSecondary,
          onPressed: () {
            setState(() => _feedback = 1);
            context.read<ChatProvider>().submitFeedback(
              responseId: widget.message.id,
              userId: context.read<AuthProvider>().userId,
              userMessage: '',
              botResponse: widget.message.content,
              feedback: 1,
            );
          },
        ),
        IconButton(
          iconSize: 16,
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.thumb_down_outlined),
          color: AppTheme.textSecondary,
          onPressed: () {
            setState(() => _feedback = -1);
            context.read<ChatProvider>().submitFeedback(
              responseId: widget.message.id,
              userId: context.read<AuthProvider>().userId,
              userMessage: '',
              botResponse: widget.message.content,
              feedback: -1,
            );
          },
        ),
      ],
    );
  }
}

// ── Typing Indicator ───────────────────────────────────────────────────────
class _TypingIndicator extends StatefulWidget {
  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.4, end: 1.0).animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: AppTheme.primary,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.psychology_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(18),
            ),
            child: FadeTransition(
              opacity: _anim,
              child: Row(
                children: List.generate(
                  3,
                  (i) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: AppTheme.primary,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
