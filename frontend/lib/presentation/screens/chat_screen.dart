import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../providers/chat_provider.dart';
import '../providers/auth_provider.dart';
import '../../data/models/conversation.dart';

class ChatScreen extends StatefulWidget {
  final int conversationId; final String title; final int? otherUserId;
  const ChatScreen({super.key, required this.conversationId, required this.title, this.otherUserId});
  @override State<ChatScreen> createState()=>_State();
}
class _State extends State<ChatScreen>{
  final _ctrl=TextEditingController();
  Timer? _typingTimer;
  bool _isTyping=false;
  final _scroll = ScrollController();
  int? _lastCount;
  int? _lastId;

  @override void initState(){
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_){
      context.read<ChatProvider>().loadMessages(widget.conversationId);
    });
  }
  @override void dispose(){
    _typingTimer?.cancel();
    if(_isTyping) context.read<ChatProvider>().setTyping(widget.conversationId, false);
    context.read<ChatProvider>().socket.leaveConversation(widget.conversationId);
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _time(DateTime dt)=> '${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
  bool _sameDay(DateTime a, DateTime b)=> a.year==b.year && a.month==b.month && a.day==b.day;
  String _dayLabel(DateTime dt){
    final now=DateTime.now();
    if(_sameDay(dt, now)) return 'Today';
    if(_sameDay(dt, now.subtract(const Duration(days:1)))) return 'Yesterday';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  void _scrollToBottom({bool animate=true}){
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(!_scroll.hasClients) return;
      final target=_scroll.position.maxScrollExtent;
      if(animate){
        _scroll.animateTo(target, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      } else {
        _scroll.jumpTo(target);
      }
    });
  }

  @override Widget build(BuildContext context){
    final chat=context.watch<ChatProvider>();
    final auth=context.watch<AuthProvider>();
    final msgs = chat.messages[widget.conversationId] ?? [];
    final isTyping = chat.typing[widget.conversationId] ?? false;
    final isOnline = widget.otherUserId!=null ? (chat.presence[widget.otherUserId] ?? false) : false;

    if(msgs.isNotEmpty && (msgs.length!=_lastCount || msgs.last.id!=_lastId)){
      _lastCount=msgs.length; _lastId=msgs.last.id;
      _scrollToBottom();
    }

    Conversation? conv;
    try{ conv = chat.conversations.firstWhere((c)=>c.id==widget.conversationId); } catch(_){ conv=null; }
    int? otherLastRead;
    if(conv!=null){
      for(final p in conv.participants){
        if(p['userId']!=auth.user?.id && p['lastReadMessageId'] is int) otherLastRead = p['lastReadMessageId'] as int;
      }
    }

    return Scaffold(
      backgroundColor: AppColors.chatBg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        titleSpacing: 0,
        title: Row(children: [
          AppAvatar(name: widget.title, size: 38, showOnline: true, online: isOnline),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.text)),
            Text(isOnline ? 'online' : 'offline', style: TextStyle(fontSize: 12, color: isOnline ? AppColors.online : AppColors.textMuted)),
          ]),
        ]),
      ),
      body: Column(children: [
        Expanded(
          child: msgs.isEmpty
            ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(width: 80, height: 80, decoration: BoxDecoration(color: AppColors.indigoLight, shape: BoxShape.circle), child: const Icon(Icons.waving_hand, size: 40, color: AppColors.indigo)),
                const SizedBox(height: 14),
                Text('Say hi to ${_getName(widget.title)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text)),
                const SizedBox(height: 4),
                const Text('Start the conversation!', style: TextStyle(color: AppColors.textMuted)),
              ]))
            : Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter,
                    colors: [AppColors.chatBg, Color(0xFFE8EFFA)],
                  ),
                ),
                child: ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  itemCount: msgs.length,
                  itemBuilder: (context, i){
                    final m=msgs[i];
                    final isMe = m.senderId==auth.user?.id;
                    final showDay = i==0 || !_sameDay(m.createdAt, msgs[i-1].createdAt);
                    final isFirst = i>0 && msgs[i-1].senderId==m.senderId && _sameDay(m.createdAt, msgs[i-1].createdAt) ? false : true;
                    final isLast = i<msgs.length-1 && msgs[i+1].senderId==m.senderId && _sameDay(m.createdAt, msgs[i+1].createdAt) ? false : true;
                    final seen = isMe && otherLastRead!=null && otherLastRead >= m.id;
                    return Column(children: [
                      if(showDay) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: _DayDivider(_dayLabel(m.createdAt))),
                      Align(
                        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width*.72),
                          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: bubbleDecoration(isMe: isMe, isFirst: isFirst, isLast: isLast),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                            Text(m.content, style: TextStyle(fontSize: 15, height: 1.3, color: isMe ? Colors.white : AppColors.text)),
                            const SizedBox(height: 4),
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              Text(_time(m.createdAt), style: TextStyle(fontSize: 10.5, color: isMe ? Colors.white70 : AppColors.textMuted)),
                              if(isMe) ...[
                                const SizedBox(width: 4),
                                Icon(seen ? Icons.done_all : Icons.done, size: 14, color: seen ? AppColors.tealLight : (isMe ? Colors.white70 : Colors.grey)),
                              ],
                            ]),
                          ]),
                        ),
                      ),
                    ]);
                  },
                ),
              ),
        ),
        if(isTyping) Padding(padding: const EdgeInsets.only(left: 16, bottom: 2), child: Align(alignment: Alignment.centerLeft, child: _TypingDots())),
        _buildInputBar(chat),
        const SizedBox(height: 6),
      ]),
    );
  }

  String _getName(String s)=> s.trim().isEmpty ? 'there' : s.split(' ').first;

  Widget _buildInputBar(ChatProvider chat){
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .06), blurRadius: 10, offset: const Offset(0, 3))]),
      child: Row(children: [
        Expanded(child: TextField(
          controller: _ctrl,
          minLines: 1,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Type a message…', border: InputBorder.none, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10), isCollapsed: true),
          onChanged: _onChanged,
          onSubmitted: (_)=> _send(chat),
        )),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          child: IconButton(
            style: IconButton.styleFrom(backgroundColor: AppColors.indigo, foregroundColor: Colors.white, disabledBackgroundColor: Colors.grey.shade300),
            onPressed: _ctrl.text.trim().isEmpty ? null : ()=> _send(chat),
            icon: const Icon(Icons.send_rounded, size: 22),
          ),
        ),
      ]),
    );
  }

  void _onChanged(String v){
    final chat = context.read<ChatProvider>();
    if(v.trim().isNotEmpty && !_isTyping){
      _isTyping=true;
      chat.setTyping(widget.conversationId, true);
    }
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 2), (){
      if(_isTyping){
        _isTyping=false;
        chat.setTyping(widget.conversationId, false);
      }
    });
    if(v.trim().isEmpty && _isTyping){
      _isTyping=false;
      chat.setTyping(widget.conversationId, false);
      _typingTimer?.cancel();
    }
    setState((){});
  }

  void _send(ChatProvider chat){
    final t=_ctrl.text.trim();
    if(t.isEmpty) return;
    chat.sendMessage(widget.conversationId, t);
    _ctrl.clear();
    _isTyping=false;
    chat.setTyping(widget.conversationId, false);
    _typingTimer?.cancel();
    setState((){});
  }
}

class _DayDivider extends StatelessWidget {
  final String label;
  const _DayDivider(this.label);
  @override Widget build(BuildContext context){
    return Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .7), borderRadius: BorderRadius.circular(14)), child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted))));
  }
}

class _TypingDots extends StatefulWidget {
  @override State<_TypingDots> createState()=>_TypingDotsState();
}
class _TypingDotsState extends State<_TypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override void dispose(){ _c.dispose(); super.dispose();}
  @override Widget build(BuildContext context){
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .05), blurRadius: 6, offset: const Offset(0, 2))]),
      child: Row(mainAxisSize: MainAxisSize.min, children: List.generate(3, (i)=> AnimatedBuilder(
        animation: _c,
        builder: (_, _){
          final phase = (_c.value + i*.2) % 1;
          return Container(
            width: 8, height: 8, margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(color: AppColors.indigo.withValues(alpha: .3 + (1-phase)*.7), shape: BoxShape.circle),
          );
        },
      ))),
    );
  }
}