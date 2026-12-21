### Task 3: Frontend model + ApiService

**Files:**
- Create: `frontend/lib/data/models/story.dart`
- Modify: `frontend/lib/data/api_service.dart`

**Interfaces:**
- Produces: `StoryFeedItem` with fields `int id; String content; DateTime createdAt; DateTime expiresAt; int authorId; String authorUsername; bool isMine; bool viewed; int viewsCount; List<Map<String,dynamic>> viewers;` — `viewed` is mutable; factory `StoryFeedItem.fromJson(Map<String,dynamic>)` reading `story`, `author`, top-level flags.
- ApiService methods: `Future<Map<String,dynamic>> createStory(String content)`, `Future<List<StoryFeedItem>> getStoryFeed()`, `Future<Map<String,dynamic>> viewStory(int id)`, `Future<void> deleteStory(int id)`.

- [ ] **Step 1: Create `story.dart`**

```dart
class StoryFeedItem {
  final int id;
  final String content;
  final DateTime createdAt;
  final DateTime expiresAt;
  final int authorId;
  final String authorUsername;
  final bool isMine;
  bool viewed;
  final int viewsCount;
  final List<Map<String, dynamic>> viewers;

  StoryFeedItem({required this.id, required this.content, required this.createdAt, required this.expiresAt, required this.authorId, required this.authorUsername, required this.isMine, required this.viewed, required this.viewsCount, required this.viewers});

  factory StoryFeedItem.fromJson(Map<String, dynamic> j) {
    final story = j['story'] as Map<String, dynamic>;
    final author = j['author'] as Map<String, dynamic>? ?? const {};
    return StoryFeedItem(
      id: story['id'],
      content: story['content'],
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
```

- [ ] **Step 2: Add ApiService methods**

In `frontend/lib/data/api_service.dart`, add `import 'models/story.dart';` and these methods (inside the class, after `markRead`):

```dart
  Future<Map<String,dynamic>> createStory(String content) async {
    final r = await dio.post('/api/stories', data: {'content': content});
    return r.data;
  }
  Future<List<StoryFeedItem>> getStoryFeed() async {
    final r = await dio.get('/api/stories/feed');
    return (r.data['items'] as List).map((e)=>StoryFeedItem.fromJson(Map<String,dynamic>.from(e))).toList();
  }
  Future<Map<String,dynamic>> viewStory(int id) async {
    final r = await dio.get('/api/stories/$id');
    return r.data;
  }
  Future<void> deleteStory(int id) async {
    await dio.delete('/api/stories/$id');
  }
```

- [ ] **Step 3: Analyze**

Run: `flutter analyze` in `frontend/`. Expected: no new issues (pre-existing infos in `api_service.dart:66` and `socket_service.dart` may remain).

---

