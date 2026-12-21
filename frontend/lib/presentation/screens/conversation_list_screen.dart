import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../providers/chat_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/story_provider.dart';
import '../widgets/stories_row.dart';
import 'search_screen.dart';
import 'chat_screen.dart';
import 'profile_screen.dart';

class ConversationListScreen extends StatefulWidget {
  const ConversationListScreen({super.key});
  @override State<ConversationListScreen> createState()=>_State();
}
class _State extends State<ConversationListScreen>{
  @override void initState(){
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_){
      final auth = context.read<AuthProvider>();
      if (auth.isAuth && auth.token!=null) {
        final chat = context.read<ChatProvider>();
        if (chat.socket.socket==null || !(chat.socket.socket!.connected)) {
          chat.connectSocket(auth.token!);
        }
        chat.loadConversations();
        context.read<StoryProvider>().loadFeed();
      } else {
        Navigator.pushReplacementNamed(context, '/login');
      }
    });
  }
  String _time(DateTime dt){
    final d=DateTime.now().difference(dt);
    if(d.inMinutes<1) return 'now';
    if(d.inMinutes<60) return '${d.inMinutes}m';
    if(d.inHours<24) return '${d.inHours}h';
    if(d.inDays<7) return '${d.inDays}d';
    return '${dt.month}/${dt.day}';
  }
  @override Widget build(BuildContext context){
    final chat=context.watch<ChatProvider>();
    final auth=context.watch<AuthProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search), tooltip: 'New chat',
            onPressed: ()=> Navigator.push(context, MaterialPageRoute(builder: (_)=> const SearchScreen())),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (v) async {
              if(v=='profile'){
                await Navigator.push(context, MaterialPageRoute(builder: (_)=> const ProfileScreen()));
                if(!mounted) return;
                setState((){});
              } else if(v=='logout'){
                final nav = Navigator.of(context);
                context.read<ChatProvider>().disconnectSocket();
                await auth.logout();
                if(mounted) nav.pushReplacementNamed('/login');
              }
            },
            itemBuilder: (_)=> const [
              PopupMenuItem(value: 'profile', child: Row(children: [Icon(Icons.person_outline, color: AppColors.indigo, size: 20), SizedBox(width: 8), Text('Profile')])),
              PopupMenuDivider(),
              PopupMenuItem(value: 'logout', child: Row(children: [Icon(Icons.logout, color: Colors.redAccent, size: 20), SizedBox(width: 8), Text('Log out')])),
            ],
          ),
        ],
      ),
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
    );
  }

  Widget _buildBody(ChatProvider chat){
    final auth = context.read<AuthProvider>();
    if (chat.loading && chat.conversations.isEmpty) return const Center(child: CircularProgressIndicator(color: AppColors.indigo));
    if (chat.conversations.isEmpty) {
      return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
        const SizedBox(height: 120),
        Center(child: Container(width: 96, height: 96, decoration: BoxDecoration(color: AppColors.indigoLight, shape: BoxShape.circle), child: const Icon(Icons.forum_outlined, size: 44, color: AppColors.indigo))),
        const SizedBox(height: 20),
        const Text('No conversations yet', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.text)),
        const SizedBox(height: 6),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 40), child: Text('Tap the search icon to find users and start a private chat.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted))),
      ]);
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: chat.conversations.length,
      separatorBuilder: (_, _)=> const Divider(height: 1, indent: 84, color: Color(0xFFEDF0F7)),
      itemBuilder: (_, i){
        final c=chat.conversations[i];
        final isOnline = c.otherUserId!=null ? (chat.presence[c.otherUserId] ?? false) : false;
final latest = c.latestMessage;
                final isMine = latest!=null && latest.senderId==auth.user?.id;
                final preview = latest == null ? 'No messages yet' : (isMine ? 'You: ${latest.content}' : latest.content);
        return InkWell(
          onTap: ()async{
            await Navigator.push(context, MaterialPageRoute(builder: (_)=> ChatScreen(conversationId: c.id, title: c.displayName, otherUserId: c.otherUserId)));
            if(mounted) chat.loadConversations();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(children: [
              AppAvatar(name: c.displayName, size: 52, showOnline: true, online: isOnline),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.displayName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text)),
                const SizedBox(height: 3),
                Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.unreadCount>0 ? AppColors.text : AppColors.textMuted, fontWeight: c.unreadCount>0 ? FontWeight.w600 : FontWeight.w400)),
              ])),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(_time(c.updatedAt), style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                const SizedBox(height: 6),
                if(c.unreadCount>0) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: const BoxDecoration(color: AppColors.indigo, shape: BoxShape.circle), child: Text('${c.unreadCount}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)))
              ]),
            ]),
          ),
        );
      },
    );
  }
}