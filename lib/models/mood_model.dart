class MoodEntry {
  final String id;
  final String userId;
  final String mood;
  final List<String> emotions;
  final String note;
  final String source; // 'manual' or 'chat'
  final DateTime timestamp;

  MoodEntry({
    required this.id,
    required this.userId,
    required this.mood,
    required this.emotions,
    required this.note,
    required this.source,
    required this.timestamp,
  });

  factory MoodEntry.fromJson(Map<String, dynamic> json) {
    return MoodEntry(
      id:        json['id']     ?? '',
      userId:    json['user_id'] ?? '',
      mood:      json['mood']   ?? '',
      emotions:  List<String>.from(json['emotions'] ?? []),
      note:      json['note']   ?? '',
      source:    json['source'] ?? 'manual',
      timestamp: DateTime.parse(json['timestamp'] ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() => {
    'user_id':   userId,
    'mood':      mood,
    'emotions':  emotions,
    'note':      note,
    'source':    source,
    'timestamp': timestamp.toIso8601String(),
  };

  // Mood emoji helper
  String get moodEmoji {
    switch (mood) {
      case 'positive': return '😊';
      case 'negative': return '😔';
      default:         return '😐';
    }
  }

  // Mood color helper
  String get moodColor {
    switch (mood) {
      case 'positive': return '#43A047';
      case 'negative': return '#E53935';
      default:         return '#FF8F00';
    }
  }
}