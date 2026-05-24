class Message {
  final String id;
  final String content;
  final String role; // 'user' or 'bot'
  final DateTime timestamp;
  final Map<String, dynamic>? predictions;
  final Map<String, dynamic>? rules;
  final bool? escalated;

  Message({
    required this.id,
    required this.content,
    required this.role,
    required this.timestamp,
    this.predictions,
    this.rules,
    this.escalated,
  });

  bool get isUser => role == 'user';
  bool get isBot => role == 'bot';

  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      id: json['id'] ?? '',
      content: json['content'] ?? '',
      role: json['role'] ?? 'user',
      timestamp: DateTime.parse(
        json['timestamp'] ?? DateTime.now().toIso8601String(),
      ),
      predictions: json['metadata']?['predictions'] ?? json['predictions'],
      rules: json['metadata']?['rules'] ?? json['rules'],
      escalated: json['metadata']?['escalated'] ?? json['escalated'],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'content': content,
    'role': role,
    'timestamp': timestamp.toIso8601String(),
  };
}
