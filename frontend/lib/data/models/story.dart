class StoryFeedItem {
  final int id;
  final String type;
  final String? content;
  final String? mediaUrl;
  final int? durationMs;
  final DateTime createdAt;
  final DateTime expiresAt;
  final int authorId;
  final String authorUsername;
  final bool isMine;
  bool viewed;
  final int viewsCount;
  final List<Map<String, dynamic>> viewers;

  StoryFeedItem({required this.id, required this.type, this.content, this.mediaUrl, this.durationMs, required this.createdAt, required this.expiresAt, required this.authorId, required this.authorUsername, required this.isMine, required this.viewed, required this.viewsCount, required this.viewers});

  factory StoryFeedItem.fromJson(Map<String, dynamic> j) {
    final story = j['story'] as Map<String, dynamic>;
    final author = j['author'] as Map<String, dynamic>? ?? const {};
    return StoryFeedItem(
      id: story['id'],
      type: story['type'] ?? 'TEXT',
      content: story['content'],
      mediaUrl: story['mediaUrl'],
      durationMs: story['durationMs'],
      createdAt: DateTime.parse(story['createdAt']),
      expiresAt: DateTime.parse(story['expiresAt']),
      authorId: author['id'] ?? 0,
      authorUsername: author['username'] ?? 'Unknown',
      isMine: j['isMine'] ?? false,
      viewed: j['viewed'] ?? false,
      viewsCount: j['viewsCount'] ?? 0,
      viewers: (j['viewers'] as List?)?.cast<Map<String, dynamic>>() ?? [],
    );
  }
}
