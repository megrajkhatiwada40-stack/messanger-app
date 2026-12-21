import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import '../../core/theme.dart';
import '../../data/api_service.dart';
import '../../data/models/story.dart';
import '../providers/story_provider.dart';

class StoryViewerScreen extends StatefulWidget {
  final List<StoryFeedItem> items;
  final int initialIndex;
  const StoryViewerScreen({super.key, required this.items, required this.initialIndex});
  @override State<StoryViewerScreen> createState()=>_StoryViewerScreenState();
}
class _StoryViewerScreenState extends State<StoryViewerScreen> {
  late List<List<StoryFeedItem>> _groups;
  late int _giStart;
  late int _siStart;
  late PageController _pc;
  int _gi = 0;

  static List<List<StoryFeedItem>> _groupByAuthor(List<StoryFeedItem> items) {
    final map = <int, List<StoryFeedItem>>{};
    for (final it in items) map.putIfAbsent(it.authorId, () => []).add(it);
    return map.values.toList();
  }
  static (int, int) _locate(List<List<StoryFeedItem>> groups, int flatIndex) {
    var i = flatIndex;
    for (var g = 0; g < groups.length; g++) {
      if (i < groups[g].length) return (g, i);
      i -= groups[g].length;
    }
    return (0, 0);
  }

  @override void initState(){
    super.initState();
    _groups = _groupByAuthor(widget.items);
    final loc = _locate(_groups, widget.initialIndex);
    _giStart = loc.$1;
    _siStart = loc.$2;
    _gi = _giStart;
    _pc = PageController(initialPage: _giStart);
  }

  @override void dispose(){ _pc.dispose(); super.dispose(); }

  @override Widget build(BuildContext context){
    return Scaffold(
      backgroundColor: AppColors.indigoDark,
      body: PageView.builder(
        controller: _pc,
        itemCount: _groups.length,
        onPageChanged: (i) => setState(() => _gi = i),
        itemBuilder: (_, gi) {
          return _StoryPage(
            key: ValueKey(gi),
            group: _groups[gi],
            initialIndex: gi == _giStart ? _siStart : 0,
            isCurrent: gi == _gi,
            hasPrevUser: gi > 0,
            hasNextUser: gi < _groups.length - 1,
            onNextUser: gi < _groups.length - 1
              ? () => _pc.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeIn)
              : () => Navigator.pop(context),
            onPrevUser: gi > 0
              ? () => _pc.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeIn)
              : () {},
          );
        },
      ),
    );
  }
}

class _StoryPage extends StatefulWidget {
  final List<StoryFeedItem> group;
  final int initialIndex;
  final bool isCurrent;
  final bool hasPrevUser;
  final bool hasNextUser;
  final VoidCallback onNextUser;
  final VoidCallback onPrevUser;
  const _StoryPage({super.key, required this.group, required this.initialIndex, required this.isCurrent, required this.hasPrevUser, required this.hasNextUser, required this.onNextUser, required this.onPrevUser});
  @override State<_StoryPage> createState()=>_StoryPageState();
}
class _StoryPageState extends State<_StoryPage> {
  late int _i = widget.initialIndex;
  Timer? _timer;
  VideoPlayerController? _video;
  int _vidIndex = -1;
  bool _hold = false;

  bool get _active => widget.isCurrent && !_hold;

  @override void initState(){ super.initState(); _markSeen(); _resume(); }
  @override void didUpdateWidget(_StoryPage old){
    super.didUpdateWidget(old);
    if (old.isCurrent != widget.isCurrent) _resume();
  }
  @override void dispose(){
    _timer?.cancel();
    _video?.removeListener(_onVideo);
    _video?.dispose();
    super.dispose();
  }

  void _resume() {
    final it = widget.group[_i];
    final isVideo = it.type == 'VIDEO' && it.mediaUrl != null;
    if (_video != null && (!isVideo || _vidIndex != _i)) {
      _video!.removeListener(_onVideo);
      _video!.dispose();
      _video = null;
    }
    _timer?.cancel();
    if (!_active) {
      if (_video != null) _video!.pause();
      return;
    }
    if (isVideo) {
      if (_video == null) {
        final c = VideoPlayerController.networkUrl(Uri.parse(ApiService().resolveMediaUrl(it.mediaUrl!)));
        _vidIndex = _i;
        setState(() => _video = c);
        c.addListener(_onVideo);
        c.initialize().then((_) {
          if (mounted && _active) {
            setState((){});
            c.play();
          }
        }).catchError((_) { c.dispose(); });
      } else {
        _video!.play();
      }
    } else {
      _startTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 5), () {
      if (_active) _go(1);
    });
  }

  void _onVideo() {
    final c = _video;
    if (c == null) return;
    if (_active && c.value.isInitialized && !c.value.isPlaying && c.value.position >= c.value.duration) {
      _go(1);
    }
    if (mounted) setState((){});
  }

  void _go(int dir) {
    final n = _i + dir;
    if (n < 0) { widget.onPrevUser(); return; }
    if (n >= widget.group.length) { widget.onNextUser(); return; }
    setState(() => _i = n);
    _markSeen();
    _resume();
  }

  void _markSeen() {
    final it = widget.group[_i];
    if (!it.isMine && !it.viewed && mounted) context.read<StoryProvider>().viewStory(it.id);
  }

  bool get _hasNext => _i < widget.group.length - 1 || widget.hasNextUser;
  bool get _hasPrev => _i > 0 || widget.hasPrevUser;

  String _relTime(DateTime dt){
    final d=DateTime.now().difference(dt);
    if(d.inMinutes<1) return 'now';
    if(d.inMinutes<60) return '${d.inMinutes}m';
    if(d.inHours<24) return '${d.inHours}h';
    return '${d.inDays}d';
  }

  Widget _navArrow(IconData icon, String tooltip, VoidCallback onTap, {bool hidden = false, Color color = Colors.white70}) => hidden
      ? const SizedBox(width: 48)
      : IconButton(icon: Icon(icon, color: color, size: 34), tooltip: tooltip, onPressed: onTap);

  @override Widget build(BuildContext context){
    final it = widget.group[_i];
    final isText = it.type == 'TEXT';
    final fg = isText ? const Color(0xFF1E2440) : Colors.white;
    final fgMuted = isText ? const Color(0xFF9AA3B5) : Colors.white70;
    final barOn = isText ? const Color(0xFF312E81) : Colors.white;
    final barOff = isText ? const Color(0xFFDCE2F0) : Colors.white24;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => _go(d.globalPosition.dx < MediaQuery.of(context).size.width / 2 ? -1 : 1),
      onLongPressStart: (_) {
        if (!_active) return;
        setState(() => _hold = true);
        _timer?.cancel();
        if (_video != null) _video!.pause();
      },
      onLongPressEnd: (_) {
        if (!_hold) return;
        setState(() => _hold = false);
        _resume();
      },
      onLongPressCancel: () {
        if (!_hold) return;
        setState(() => _hold = false);
        _resume();
      },
      child: Container(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: isText ? [const Color(0xFFFFFFFF), const Color(0xFFEDF0FA)] : const [Color(0xFF312E81), Color(0xFF1E1B4B)])),
        child: SafeArea(
          child: Column(children: [
            const SizedBox(height: 10),
            _ProgressRow(count: widget.group.length, current: _i, onColor: barOn, offColor: barOff),
            const SizedBox(height: 8),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
              AppAvatar(name: it.authorUsername, size: 40, showOnline: false),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(it.authorUsername, style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
                Text(it.isMine ? 'Your story' : _relTime(it.createdAt), style: TextStyle(color: fgMuted, fontSize: 12)),
              ]),
              const Spacer(),
              if(it.isMine)
                IconButton(icon: Icon(Icons.delete_outline, color: fgMuted), onPressed: ()=> _confirmDelete()),
              IconButton(icon: Icon(Icons.close, color: fgMuted), onPressed: ()=> Navigator.pop(context)),
            ])),
            Expanded(
              child: Stack(children: [
                Center(child: _content(it, isText)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _navArrow(Icons.chevron_left, 'Previous story', () => _go(-1), hidden: !_hasPrev, color: fgMuted),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: _navArrow(Icons.chevron_right, 'Next story', () => _go(1), hidden: !_hasNext, color: fgMuted),
                ),
              ]),
            ),
            if(it.isMine)
              Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), child: Column(children: [
                Text('Viewed by', style: TextStyle(color: fgMuted, fontSize: 13)),
                const SizedBox(height: 8),
                if(it.viewers.isEmpty)
                  Text('No one yet', style: TextStyle(color: fgMuted, fontSize: 13))
                else
                  Wrap(spacing: 12, children: it.viewers.map((v)=> Column(children: [
                    AppAvatar(name: v['username'] ?? '', size: 40, showOnline: false),
                    const SizedBox(height: 4),
                    Text(v['username'] ?? '', style: TextStyle(color: fgMuted, fontSize: 11)),
                  ])).toList()),
              ])),
          ]),
        ),
      ),
    );
  }

  Widget _content(StoryFeedItem it, bool isText) {
    if (it.type == 'IMAGE' && it.mediaUrl != null) {
      return Center(child: InteractiveViewer(child: Image.network(ApiService().resolveMediaUrl(it.mediaUrl!), fit: BoxFit.contain)));
    }
    if (it.type == 'VIDEO') {
      final video = _video;
      if (video != null && video.value.isInitialized) {
        return Center(child: AspectRatio(aspectRatio: video.value.aspectRatio, child: VideoPlayer(video)));
      }
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    return SingleChildScrollView(padding: const EdgeInsets.all(32), child: Text(it.content ?? '', textAlign: TextAlign.center, style: TextStyle(color: isText ? const Color(0xFF1E2440) : Colors.white, fontSize: 22, fontWeight: FontWeight.w600, height: 1.4)));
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
      final deleted = await sp.deleteStory(widget.group[_i].id);
      if(deleted && mounted) Navigator.pop(context);
    }
  }
}

class _ProgressRow extends StatelessWidget {
  final int count; final int current;
  final Color onColor; final Color offColor;
  const _ProgressRow({required this.count, required this.current, required this.onColor, required this.offColor});
  @override Widget build(BuildContext context){
    return Row(children: List.generate(count, (i)=> Expanded(child: Container(
      height: 3,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(color: i <= current ? onColor : offColor, borderRadius: BorderRadius.circular(2)),
    ))));
  }
}