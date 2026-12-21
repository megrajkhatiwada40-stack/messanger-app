### Task 4: StoryProvider + registration

**Files:**
- Create: `frontend/lib/presentation/providers/story_provider.dart`
- Modify: `frontend/lib/main.dart`

**Interfaces:**
- Consumes: `ApiService`, `StoryFeedItem`.
- Produces: `StoryProvider extends ChangeNotifier` with:
  - `List<StoryFeedItem> feed` (mutable), `bool loading`, `String? lastError`.
  - `Future<void> loadFeed()` — replaces `feed` from `api.getStoryFeed()`.
  - `Future<Map<String,dynamic>?> createStory(String content)` — returns server map or `null` on error.
  - `Future<void> viewStory(int id)` — calls API; on success sets matching non-mine feed item's `viewed = true` and notifies.
  - `Future<bool> deleteStory(int id)` — calls API; returns success bool.
  - getters: `StoryFeedItem? get mine` (first `isMine` item), `List<StoryFeedItem> get friends`.

- [ ] **Step 1: Create `story_provider.dart`**

```dart
import 'package:flutter/foundation.dart';
import '../../data/api_service.dart';
import '../../data/models/story.dart';

class StoryProvider extends ChangeNotifier {
  final ApiService api;
  StoryProvider(this.api);

  List<StoryFeedItem> feed = [];
  bool loading = false;
  String? lastError;

  StoryFeedItem? get mine => feed.where((f) => f.isMine).firstOrNull;
  List<StoryFeedItem> get friends => feed.where((f) => !f.isMine).toList();

  Future<void> loadFeed() async {
    loading = true;
    notifyListeners();
    try {
      feed = await api.getStoryFeed();
      lastError = null;
    } catch (e) {
      lastError = 'Could not load stories';
    }
    loading = false;
    notifyListeners();
  }

  Future<Map<String, dynamic>?> createStory(String content) async {
    try {
      final r = await api.createStory(content);
      lastError = null;
      return r;
    } catch (e) {
      lastError = 'Could not post story';
      return null;
    }
  }

  Future<void> viewStory(int id) async {
    try {
      await api.viewStory(id);
      for (final f in feed) {
        if (!f.isMine && f.id == id) {
          f.viewed = true;
        }
      }
      notifyListeners();
    } catch (e) {
      // ignore — viewer shouldn't block on a failed read receipt
    }
  }

  Future<bool> deleteStory(int id) async {
    try {
      await api.deleteStory(id);
      lastError = null;
      return true;
    } catch (e) {
      lastError = 'Could not delete story';
      return false;
    }
  }
}
```

Note: `firstOrNull` requires Dart 3 — available (Dart 3.13).

- [ ] **Step 2: Register in `main.dart`**

Add import `import 'presentation/providers/story_provider.dart';` and add to the providers list (after `ChatProvider`):

```dart
ChangeNotifierProvider(create: (_)=> StoryProvider(api)),
```

- [ ] **Step 3: Analyze**

Run: `flutter analyze` in `frontend/`. Expected: no new issues.

---

