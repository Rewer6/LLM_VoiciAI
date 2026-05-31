class ChatMessage {
  final String role;
  final String content;
  final String type;
  final DateTime timestamp;
  final int audioDurationSeconds;

  ChatMessage({
    required this.role,
    required this.content,
    required this.type,
    required this.timestamp,
    this.audioDurationSeconds = 0,
  });

  Map<String, dynamic> toMap() => {
        'role': role,
        'content': content,
        'type': type,
        'timestamp': timestamp.toIso8601String(),
        'audioDurationSeconds': audioDurationSeconds,
      };

  factory ChatMessage.fromMap(Map<String, dynamic> map) => ChatMessage(
        role: map['role'] as String,
        content: map['content'] as String,
        type: map['type'] as String? ?? 'text',
        timestamp: _parseTimestamp(map['timestamp']),
        audioDurationSeconds: map['audioDurationSeconds'] as int? ?? 0,
      );

  ChatMessage copyWith({String? content}) => ChatMessage(
        role: role,
        content: content ?? this.content,
        type: type,
        timestamp: timestamp,
        audioDurationSeconds: audioDurationSeconds,
      );

  static DateTime _parseTimestamp(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    // Firestore Timestamp — use duck typing to avoid importing cloud_firestore
    try {
      return (value as dynamic).toDate() as DateTime;
    } catch (_) {
      return DateTime.now();
    }
  }
}
