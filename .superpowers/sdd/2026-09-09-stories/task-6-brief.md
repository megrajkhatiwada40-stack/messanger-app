### Task 6: StoryViewerScreen

**Files:**
- Create: `frontend/lib/presentation/screens/story_viewer_screen.dart`

**Interfaces:**
- Consumes: `StoryProvider`, `StoryFeedItem`, `AppColors`/`AppAvatar`/`AppGradients`.
- Produces: `StoryViewerScreen({required List<StoryFeedItem> items, required int initialIndex})` — full-screen:
  - Auto-advances every 5s; tap right half → next, tap left half → prev; reaching the last advances past → pops.
  - Calls `StoryProvider.viewStory(id)` when displaying a friend's story (marks seen + server read receipt).
  - Own story shows a "Viewed by" avatar row and a delete button.

- [ ] **Step 1: Create `story_viewer_screen.dart`**

```dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../data/models/story.dart';
import '../providers/story_provider.dart';

class StoryViewerScreen extends StatefulWidget {
  final List<StoryFeedItem> items;
  final int initialIndex;
  const StoryViewerScreen({super.key, required this.items, required this.initialIndex});
  @override State<StoryViewerScreen> createState()=>_StoryViewerScreenState();
}
class _StoryViewerScreenState extends State<StoryViewerScreen> {
  late int _i = widget.initialIndex;
  Timer? _timer;

  @override void initState(){ super.initState(); _startAuto(); _markSeen(); }
  @override void dispose(){ _timer?.cancel(); super.dispose(); }

  void _startAuto(){
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 5), (){
      if(_i < widget.items.length-1){ setState(()=> _i++); _markSeen(); _startAuto(); }
      else { Navigator.of(context).pop(); }
    });
  }
  void _markSeen(){
    final it = widget.items[_i];
    if(!it.isMine && !it.viewed) context.read<StoryProvider>().viewStory(it.id);
  }
  void _go(int dir){
    final n = _i + dir;
    if(n < 0 || n >= widget.items.length){ Navigator.of(context).pop(); return; }
    setState(()=> _i = n);
    _startAuto();
    _markSeen();
  }

  String _relTime(DateTime dt){
    final d=DateTime.now().difference(dt);
    if(d.inMinutes<1) return 'now';
    if(d.inMinutes<60) return '${d.inMinutes}m';
    if(d.inHours<24) return '${d.inHours}h';
    return '${d.inDays}d';
  }

  @override Widget build(BuildContext context){
    final it = widget.items[_i];
    return Scaffold(
      backgroundColor: AppColors.indigoDark,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d)=> _go((d.globalPosition - Offset(0,0)).dx < MediaQuery.of(context).size.width/2 ? -1 : 1),
        child: Container(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF312E81), Color(0xFF1E1B4B)])),
          child: SafeArea(
            child: Column(children: [
              const SizedBox(height: 10),
              _ProgressRow(count: widget.items.length, current: _i),
              const SizedBox(height: 8),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
                AppAvatar(name: it.authorUsername, size: 40, showOnline: false),
                const SizedBox(width: 12),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(it.authorUsername, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  Text(it.isMine ? 'Your story' : _relTime(it.createdAt), style: const TextStyle(color: Colors.white60, fontSize: 12)),
                ]),
                const Spacer(),er
                if(it.isMine)
                  IconButton(icon: const Icon(Icons.delete_outline, color: Colors.white70), onPressed: ()=> _confirmDelete()),
                IconButton(icon: const Icon(Icons.close, color: Colors.white70), onPressed: ()=> Navigator.pop(context)),
              ])),
              Expanded(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(32), child: Text(it.content, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w500, height: 1.4)))),
              if(it.isMine)
                Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), child: Column(children: [
                  const Text('Viewed by', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 8),
                  if(it.viewers.isEmpty)
                    const Text('No one yet', style: TextStyle(color: Colors.white54, fontSize: 13))
                  else
                    Wrap(spacing: 12, children: it.viewers.map((v)=> Column(children: [
                      AppAvatar(name: v['username'] ?? '', size: 40, showOnline: false),
                      const SizedBox(height: 4),
                      Text(v['username'] ?? '', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    ])).toList()),
                ]),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(context: context, builder: (_)=> AlertDialog(
      title: const Text('Delete story?'),
      content: const Text('This story will be removed for everyone.'),
      actions: [
        TextButton(onPressed: ()=> Navigator.pop(context, false), child: const Text('Cancel')),
        TextButton(onPressed: ()=> Navigator.pop(context, true), child: const Text('Delete', style: TextStyle(color: Colors.redAccent))),
      ],
    ));
    if(ok==true && mounted){
      final sp = context.read<StoryProvider>();
      final deleted = await sp.deleteStory(it0.id);
      if(deleted && mounted) Navigator.pop(context);
    }
  }
}

class _ProgressRow extends StatelessWidget {
  final int count; final int current;
  const _ProgressRow({required this.count, required this.current});
  @override Widget build(BuildContext context){
    return Row(children: List.generate(count, (i)=> Expanded(child: Container(
      height: 3,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(color: i <= current ? Colors.white : Colors.white24, borderRadius: BorderRadius.circular(2)),
    ))));
  }
}
```

Note: `it0` above is a placeholder typo — the delete button must reference the current item. In the real file use the item already resolved in `build` (`it`), e.g. `await sp.deleteStory(it.id)`.

- [ ] **Step 2: Fix the placeholder and analyze**

In the `_confirmDelete` method, use the current item's id from the State (`widget.items[_i]`):

```dart
      final sp = context.read<StoryProvider>();
      final deleted = await sp.deleteStory(widget.items[_i].id);
      if(deleted && mounted) Navigator.pop(context);
```

Run: `flutter analyze` in `frontend/` — expect 0 new issues (transient Task-5 import error resolves now).

- [ ] **Step 3: Widget test smoke (keep the existing dummy test file passing)**

Run: `flutter test` in `frontend/`. Expected: All tests passed.

---

