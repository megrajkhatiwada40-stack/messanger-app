class Message {
  final int id;
  final int conversationId;
  final int senderId;
  final String content;
  final DateTime createdAt;
  final String? senderUsername;
  Message({required this.id, required this.conversationId, required this.senderId, required this.content, required this.createdAt, this.senderUsername});
  factory Message.fromJson(Map<String, dynamic> j) => Message(
    id: j['id'], conversationId: j['conversationId'], senderId: j['senderId'],
    content: j['content'], createdAt: DateTime.parse(j['createdAt']),
    senderUsername: j['sender']?['username'],
  );
}
