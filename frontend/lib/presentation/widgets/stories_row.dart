import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../data/models/story.dart';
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

  void _open({int? feedIndex, bool create = false}) async {
    final sp = context.read<StoryProvider>();
    if (create) {
      await showStoryComposeSheet(context);
    } else {
      final i = feedIndex ?? -1;
      if (i < 0) { sp.loadFeed(); return; }
      final items = List<StoryFeedItem>.from(sp.feed);
      await Navigator.push(context, MaterialPageRoute(builder: (_)=> StoryViewerScreen(items: items, initialIndex: i)));
    }
    if (mounted) sp.loadFeed();
  }

  @override Widget build(BuildContext context){
    final sp = context.watch<StoryProvider>();
    final mine = sp.mine;
    final friends = sp.friends;
    final ring = <Widget>[];
    ring.add(_Ring(
      id: 'own',
      mine: mine,
      onTap: ()=> _open(feedIndex: sp.feed.indexWhere((f)=>f.isMine), create: mine==null),
    ));
    for (final f in friends) {
      ring.add(_Ring(id: 'friend-${f.id}', feedItem: f, onTap: ()=> _open(feedIndex: sp.feed.indexWhere((x)=>x.id==f.id))));
    }
    if (ring.length == 1) {
      ring.add(const _Ring(id: 'spacer', spacer: true));
    }
    return SizedBox(
      height: 108,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), children: ring),
    );
  }
}

class _Ring extends StatelessWidget {
  final String id;
  final StoryFeedItem? feedItem;
  final StoryFeedItem? mine;
  final bool spacer;
  final VoidCallback? onTap;
  const _Ring({required this.id, this.feedItem, this.mine, this.spacer=false, this.onTap});

  @override Widget build(BuildContext context){
    final item = feedItem;
    final isMine = mine != null;
    final name = isMine ? (mine!.authorUsername.isEmpty ? 'You' : mine!.authorUsername) : (item?.authorUsername ?? '');
    final hasContent = (isMine ? true : item != null);
    if (spacer) return const SizedBox(width: 200);

    return InkWell(
      onTap: onTap,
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
