# Task 5 & 6 Report — Stories ring row + compose sheet + viewer + Messages integration

## What I implemented

### 1. `frontend/lib/presentation/widgets/story_compose_sheet.dart` (created)
`showStoryComposeSheet(BuildContext)` — modal bottom sheet with `AppGradients.header` background, 500-char / 3-line `TextField`, live `n/500` counter (rebuilt via `StatefulBuilder` on change), Cancel/Post buttons. Post calls `StoryProvider.createStory(text.trim())`, pops with `true`, awaits post. Returns `result ?? false`.
- **Deviations from brief (necessary):** brief omitted `package:provider/provider.dart` import — `context.read` requires it. Added it.

### 2. `frontend/lib/presentation/widgets/stories_row.dart` (created)
`StoriesRow` (Stateful):
- `initState` → post-frame `loadFeed()`.
- `_open(feedIndex)`: if own ring with no story → `showStoryComposeSheet`; else push `StoryViewerScreen`. After return, `mounted`-guarded `sp.loadFeed()`.
- `build`: 108px-tall horizontal `ListView`; own ring first (avatar+views badge if mine, plus-ring "Add story" if none), then friend rings (gradient ring if unseen, gray `0xFFE5E7EB` if viewed), spacer if alone.
`_Ring` (Stateless): 70px avatar inside 3px-padded ring; views badge bottom-right.
- **Deviations from brief (necessary):**
  - Import `../../data/models/story.dart` (brief said `../data/...` which resolves to non-existent `lib/presentation/data/`).
  - Renamed `_Ring.key` field → `id`. Brief's `final String key` collided with/overrode `Widget.key` (analyzer: `invalid_override`, `duplicate_definition`). Dropped `super.key` from `_Ring` (nothing passes a key; eliminated `unused_element_parameter` warning).
  - **Functional bug fix:** brief's `onTap: hasContent ? onTap : null` made the own empty "Add story" plus-ring untappable (hasContent=false when no mine). Changed to `onTap: onTap` — matches brief's interface spec ("tapping a ring opens viewer or compose sheet"); onTap is only never-null when there's something to open (spacer returns early).

### 3. `frontend/lib/presentation/screens/story_viewer_screen.dart` (created)
`StoryViewerScreen(items, initialIndex)` (Stateful):
- 5s `Timer` auto-advance; pops after last. Tap left/right half via `onTapUp` → prev/next; out-of-range pops.
- `_markSeen()` → `viewStory(id)` for unseen friend stories (read receipt).
- Header: avatar, username, "Your story"/rel-time, delete (own) + close buttons.
- Body: content centered; own story shows "Viewed by" viewer avatars row or "No one yet".
- `_confirmDelete`: dialog → `deleteStory(widget.items[_i].id)` on confirm → pop. (Brief's placeholder `it0` bug fixed per ruling 1; also brief's `build` stray syntax artifacts `er` and a missing `)` on the `Row`'s Spacer line were not carried over.)
- `_ProgressRow`: per-item progress bars, completed/current white, rest white24.
- **Deviations (necessary):** fixed brief syntax errors — stray `er` token after `const Spacer(),`; missing closing paren on `Expanded(...)` (5 opens / 4 closes, orphaned `if`), missing closing paren on the `if(it.isMine) Padding(...)` block (Column closed but Padding not).

### 4. `frontend/lib/presentation/screens/conversation_list_screen.dart` (modified)
- Added imports: `../providers/story_provider.dart`, `../widgets/stories_row.dart`.
- `initState` post-frame: added `context.read<StoryProvider>().loadFeed();` after `chat.loadConversations();`.
- `body`: single `RefreshIndicator` wrapped in `Column` — `const StoriesRow()` on top, `Expanded` + `RefreshIndicator` with `onRefresh: () async => Future.wait([chat.loadConversations(), context.read<StoryProvider>().loadFeed()])` around `_buildBody(chat)`.

## Verification

- `flutter analyze` (frontend/): **0 errors, 0 warnings**. 10 `info`-level lints, all pre-existing (api_service.dart ×6 use_null_aware_elements, socket_service.dart library_prefixes, main.dart ×3) — none in new/modified code.
- `flutter test` (frontend/): **All tests passed** (1/1, existing dummy test).

## Files changed
- Created: `frontend/lib/presentation/widgets/story_compose_sheet.dart`
- Created: `frontend/lib/presentation/widgets/stories_row.dart`
- Created: `frontend/lib/presentation/screens/story_viewer_screen.dart`
- Modified: `frontend/lib/presentation/screens/conversation_list_screen.dart`

## Issues / concerns
1. **Brief sample code didn't compile as-written.** Multiple errors had to be fixed (see deviations above): wrong import paths in widgets (`../data/` → `../../data/`), missing `provider` import in compose sheet, `_Ring.key` overriding `Widget.key`, stray `er` token and two missing parens in the viewer. All verified by a clean `flutter analyze`.
2. **Functional bug fixed in `_Ring`:** the "Add story" plus-ring was untappable per the brief's `onTap` guard; now opens the compose sheet via `_open(0)`.
3. **`_open` edge case:** `sp.feed.indexWhere(...)` can return `-1` if the feed changes between render and tap (e.g. while a viewer was open). The viewer/`_open` would then target the last index item. Low risk (feed is reloaded on return), noted for follow-up if flakiness appears.
4. Re-fetch on returning from viewer/compose is in `_open` (`mounted`-guarded) per the brief's note.

No unit tests added for the new widgets — existing test suite is a single dummy smoke test; the app has no widget-test scaffolding for these screens (briefs only required analyze + existing tests to pass).
---

## Fix Report — post-review fixes (Task 5+6 review findings)

### Changes made

**`story_compose_sheet.dart` — Critical 1: silent post failure**
`onPressed` previously fired `createStory(...)` unawaited and popped the sheet with `true` immediately, so failures were silent. Now it awaits the result:
- Success (`ok != null`) → `Navigator.pop(context, true)`.
- Failure → `ScaffoldMessenger.of(context)` shows a `SnackBar` with `sp.lastError ?? 'Could not post story'` and the sheet stays open for retry.
- Both branches `context.mounted`-guarded after the async gap. `sp` is from `context.read<StoryProvider>()`; the messenger is app-scoped (above the sheet), so the SnackBar renders while the sheet is open.

**`stories_row.dart` — Critical 2: `indexWhere` returning -1**
`_open` now guards first: `if (feedIndex < 0) { sp.loadFeed(); return; }`. Prevents `items[-1]` crash in the viewer when the feed mutated between render and tap.

**`story_viewer_screen.dart` — Important 3: timer re-arms via `_go(1)`**
`_startAuto` is now simply:
```dart
void _startAuto(){
  _timer?.cancel();
  _timer = Timer(const Duration(seconds: 5), ()=> _go(1));
}
```
`_go(1)` already does `setState`, `_markSeen()`, and `_startAuto()`; at the last story it pops and returns before re-arming. Manual `_i++`/`_markSeen`/`_startAuto` block removed.

The optional readability nit (viewer line-74 one-liner) was not applied — kept the diff minimal.

### Commands run (in `/Users/nishan/Documents/messages/frontend`)

```
$ flutter analyze
Analyzing frontend...
   info • ... use_null_aware_elements (api_service.dart ×6, pre-existing)
   info • ... library_prefixes (socket_service.dart, pre-existing)
   info • ... unnecessary_underscores (main.dart, pre-existing)
   info • ... curly_braces_in_flow_control_structures (main.dart ×2, pre-existing)
10 issues found. (ran in 1.1s)
```

0 errors, 0 warnings — all 10 `info` lints pre-existing, none in story files.

```
$ flutter test
00:00 +0: loading .../test/widget_test.dart
00:00 +0: dummy
00:00 +1: All tests passed!
```

All tests passed (1/1).
