### Task 5: StoriesRow + compose sheet + integrate into Messages screen

**Files:**
- Create: `frontend/lib/presentation/widgets/stories_row.dart`
- Create: `frontend/lib/presentation/widgets/story_compose_sheet.dart`
- Modify: `frontend/lib/presentation/screens/conversation_list_screen.dart`

**Interfaces:**
- Consumes: `StoryProvider`, `StoryFeedItem`, `AppColors`/`AppAvatar` from `core/theme.dart`.
- Produces:
  - `StoriesRow` (StatelessWidget): loads feed in `initState` via `context.read<StoryProvider>().loadFeed()`. Renders a 105px-tall horizontal row: own ring first (mine→avatar+views badge; none→plus ring labeled "Add story"), then friend rings (gradient ring if unseen, gray if viewed). Tapping a ring opens the viewer (own with story) or the compose sheet (own without). When returning from viewer/compose, calls `mounted`-guarded `loadFeed()`.
  - `showStoryComposeSheet(BuildContext)` helper in `story_compose_sheet.dart`: bottom sheet with 500-char text field + Post button. Returns `true` on successful post.

- [ ] **Step 1: Create `story_compose_sheet.dart`**

```dart
import 'package:flutter/material.dart';
import '../providers/story_provider.dart';
import '../../core/theme.dart';

Future<bool> showStoryComposeSheet(BuildContext context) async {
  final controller = TextEditingController();
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) {
      return StatefulBuilder(builder: (context, setSheet) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: AppGradients.header,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Add to your story', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  maxLength: 500,
                  maxLines: 3,
                  style: const TextStyle(color: Colors.white, fontSize: 17),
                  decoration: const InputDecoration(
                    hintText: 'Share something…',
                    counterText: '',
                    hintStyle: TextStyle(color: Colors.white54),
                    enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white38)),
                    focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white)),
                  ),
                  onChanged: (_) => setSheet((){}),
                ),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('${controller.text.length}/500', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                  const Spacer(),
                  TextButton(onPressed: ()=> Navigator.pop(context, false), child: const Text('Cancel', style: TextStyle(color: Colors.white70))),
                  if (controller.text.trim().isNotEmpty)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.indigo, minimumSize: const Size(0, 40)),
                      onPressed: () async {
                        final post = context.read<StoryProvider>().createStory(controller.text.trim());
                        Navigator.pop(context, true);
                        await post;
                      },
                      child: const Text('Post'),
                    ),
                ]),
              ]),
            ),
          ),
        );
      });
    },
  );
  controller.dispose();
  return result ?? false;
}
```

Note: the compose sheet depends on `StoryProvider` being above it in the tree — it is, via `MultiProvider` in `main.dart`.

- [ ] **Step 2: Create `stories_row.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../data/models/story.dart';
import '../providers/story_provider.dart';
import '../screens/story_viewer_screen.dart';
import 'story_compose_sheet.dart';

class StoriesRow extends StatefulWidget {
  const StoriesRow({super.key});
  @override State<StoriesRow> createState()=>_StoriesRowState();
}
class _StoriesRowState extends State<StoriesRow> {
  @override void initState(){
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_){
      context.read<StoryProvider>().loadFeed();
    });
  }

  void _open(int feedIndex) async {
    final sp = context.read<StoryProvider>();
    final items = List<StoryFeedItem>.from(sp.feed);
    final hasMine = sp.mine != null;
    if (feedIndex == 0 && !hasMine) {
      await showStoryComposeSheet(context);
    } else {
      await Navigator.push(context, MaterialPageRoute(builder: (_)=> StoryViewerScreen(items: items, initialIndex: feedIndex)));
    }
    if (mounted) sp.loadFeed();
  }

  @override Widget build(BuildContext context){
    final sp = context.watch<StoryProvider>();
    final mine = sp.mine;
    final friends = sp.friends;
    final ring = <Widget>[];
    ring.add(_Ring(
      key: 'own',
      mine: mine,
      onTap: ()=> _open(mine==null ? 0 : sp.feed.indexWhere((f)=>f.isMine)),
    ));
    for (final f in friends) {
      ring.add(_Ring(key: 'friend-${f.id}', feedItem: f, onTap: ()=> _open(sp.feed.indexWhere((x)=>x.id==f.id))));
    }
    if (ring.length == 1) {
      ring.add(const _Ring(key: 'spacer', spacer: true));
    }
    return SizedBox(
      height: 108,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), children: ring),
    );
  }
}

class _Ring extends StatelessWidget {
  final String key;
  final StoryFeedItem? feedItem;
  final StoryFeedItem? mine;
  final bool spacer;
  final VoidCallback? onTap;
  const _Ring({super.key, required this.key, this.feedItem, this.mine, this.spacer=false, this.onTap});

  @override Widget build(BuildContext context){
    final item = feedItem;
    final isMine = mine != null;
    final name = isMine ? (mine!.authorUsername.isEmpty ? 'You' : mine!.authorUsername) : (item?.authorUsername ?? '');
    final hasContent = (isMine ? true : item != null);
    if (spacer) return const SizedBox(width: 200);

    return InkWell(
      onTap: hasContent ? onTap : null,
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(width: 78, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Stack(clipBehavior: Clip.none, children: [
          if (hasContent)
            Container(
              width: 70, height: 70,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: (isMine || (item?.viewed ?? true)) ? const LinearGradient(colors: [Color(0xFFE5E7EB), Color(0xFFE5E7EB)]) : AppGradients.header),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(color: AppColors.bg, shape: BoxShape.circle),
                child: AppAvatar(name: name, size: 60),
              ),
            )
          else ...[
            Container(width: 70, height: 70, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.indigo, width: 2)), child: const Icon(Icons.add, color: AppColors.indigo, size: 34)),
          ],
          if (isMine)
            Positioned(right: 0, bottom: 0, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: AppColors.indigo, borderRadius: BorderRadius.circular(12)),
              child: Text('${mine!.viewsCount}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
            )),
        ]),
        const SizedBox(height: 6),
        Text(isMine && !hasContent ? 'Add story' : (isMine ? 'Your story' : name), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.text)),
      ])),
    );
  }
}
```

Note: returning the viewer/compose must always be followed by `sp.loadFeed()` so rings refresh; handled in `_open`.

- [ ] **Step 3: Integrate into `conversation_list_screen.dart`**

Add imports:

```dart
import '../providers/story_provider.dart';
import '../widgets/stories_row.dart';
```

In the `body` of the Scaffold, replace the single `RefreshIndicator` child with a Column that puts `StoriesRow` above the list. Concretely change:

```dart
body: RefreshIndicator(
        color: AppColors.indigo,
        onRefresh: ()=> chat.loadConversations(),
        child: _buildBody(chat),
      ),
```

to:

```dart
body: Column(children: [
        const StoriesRow(),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.indigo,
            onRefresh: () async {
              await Future.wait([chat.loadConversations(), context.read<StoryProvider>().loadFeed()]);
            },
            child: _buildBody(chat),
          ),
        ),
      ]),
```

Also in the existing `initState` post-frame callback (which already wires chat), add story feed loading after `chat.loadConversations();`:

```dart
context.read<StoryProvider>().loadFeed();
```

- [ ] **Step 4: Analyze**

Run: `flutter analyze` in `frontend/`. Expected: no new issues. (`StoryViewerScreen` doesn't exist yet — this task intentionally references it; create next task. If you are executing tasks in order, keep Task 5 and Task 6 in the same session, or expect a transient "uri_does_not_exist" error that clears in Task 6.)

**Important:** Tasks 5 and 6 must run together or StoryViewerScreen must exist first. If executing separately, swap order: create `story_viewer_screen.dart` (Task 6 content) before running analyze here.

---

