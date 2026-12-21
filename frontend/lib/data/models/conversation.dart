import 'message.dart';
class Conversation {
  final int id;
  final bool isGroup;
  final DateTime updatedAt;
  final Message? latestMessage;
  final int unreadCount;
  final dynamic otherParticipant; // User json
  final List<dynamic> participants;
  Conversation({required this.id, required this.isGroup, required this.updatedAt, this.latestMessage, required this.unreadCount, this.otherParticipant, required this.participants});
  factory Conversation.fromJson(Map<String, dynamic> j) {
    return Conversation(
      id: j['id'], isGroup: j['isGroup'], updatedAt: DateTime.parse(j['updatedAt']),
      latestMessage: j['latestMessage'] != null ? Message.fromJson(j['latestMessage']) : null,
      unreadCount: j['unreadCount'] ?? 0,
      otherParticipant: j['otherParticipant'],
      participants: j['participants'] ?? [],
    );
  }
  String get displayName => otherParticipant?['username'] ?? 'Unknown';
  int? get otherUserId => otherParticipant?['id'];
}
