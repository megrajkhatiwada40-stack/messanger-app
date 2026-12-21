import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../providers/chat_provider.dart';
import 'chat_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override State<SearchScreen> createState()=>_State();
}
class _State extends State<SearchScreen>{
  final _q=TextEditingController();
  @override void dispose(){ _q.dispose(); super.dispose();}
  @override Widget build(BuildContext context){
    final chat=context.watch<ChatProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('New chat')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            controller: _q,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Search by username or email',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _q.text.isNotEmpty ? IconButton(icon: const Icon(Icons.close), onPressed: ()=>{ setState(()=>_q.clear()), chat.search('') }) : null,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
            onChanged: (v)=> chat.search(v),
          ),
        ),
        Expanded(child: chat.searchResults.isEmpty
          ? Center(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.person_search, size: 64, color: AppColors.indigoLight),
                const SizedBox(height: 12),
                Text(_q.text.trim().isEmpty ? 'Find someone to chat with' : 'No users found', style: const TextStyle(color: AppColors.textMuted)),
              ]),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: chat.searchResults.length,
              separatorBuilder: (_, _)=> const Divider(height: 1, indent: 84, color: Color(0xFFEDF0F7)),
              itemBuilder: (_, i){
                final u=chat.searchResults[i];
                final online = chat.presence[u.id] ?? false;
                return ListTile(
                  leading: AppAvatar(name: u.username, size: 48, showOnline: true, online: online),
                  title: Text(u.username, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.text)),
                  subtitle: Text(u.email, style: const TextStyle(color: AppColors.textMuted)),
                  trailing: FilledButton.tonal(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.indigoLight, foregroundColor: AppColors.indigoDark, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                    child: const Text('Chat'),
                    onPressed: () async {
                      final id=await chat.createConversation(pid: u.id);
                      if (!context.mounted) return;
                      if (id==null) return;
                      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_)=> ChatScreen(conversationId: id, title: u.username, otherUserId: u.id)));
                    },
                  ),
                );
              },
            ),
        ),
      ]),
    );
  }
}