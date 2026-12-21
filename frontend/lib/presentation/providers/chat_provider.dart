import 'package:flutter/foundation.dart';
import '../../data/api_service.dart';
import '../../data/socket_service.dart';
import '../../data/models/conversation.dart';
import '../../data/models/message.dart' as m;
import '../../data/models/user.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart' hide Message;

class ChatProvider extends ChangeNotifier {
  final ApiService api;
  final SocketService socket;
  List<Conversation> conversations=[];
  Map<int, List<m.Message>> messages={};
  List<User> searchResults=[];
  Map<int, bool> typing={};
  Map<int, bool> presence={};
  bool loading=false;

  final notifications = FlutterLocalNotificationsPlugin();

  ChatProvider(this.api, this.socket){
    _initNotifications();
  }
  void _initNotifications() async {
    const init = InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher'), iOS: DarwinInitializationSettings(), macOS: DarwinInitializationSettings());
    await notifications.initialize(settings: init);
  }

  void connectSocket(String token){
    final baseUrl = const String.fromEnvironment('API_URL', defaultValue: 'http://localhost:3000');
    socket.connect(token, baseUrl);
    socket.socket?.on('presence:list', (data){
      if (data is List) {
        for (final id in data) {
          if (id is int) presence[id]=true;
        }
        notifyListeners();
      }
    });
    socket.socket?.on('message:new', (data){
      final msg = m.Message.fromJson(Map<String,dynamic>.from(data));
      final list = messages[msg.conversationId] ??= [];
      // dedup by id (ack + broadcast)
      if (list.any((e)=>e.id==msg.id)) return;
      list.add(msg);
      // keep sorted
      list.sort((a,b)=>a.createdAt.compareTo(b.createdAt));
      loadConversations();
      // only notify if not currently viewing that conversation? For v1 always notify
      notifications.show(id: msg.id, title: msg.senderUsername ?? 'New message', body: msg.content, notificationDetails: const NotificationDetails(android: AndroidNotificationDetails('chat','chat', channelDescription: 'chat')));
      notifyListeners();
    });
    socket.socket?.on('typing:update', (d){
      final map = Map<String,dynamic>.from(d);
      final cid = map['conversationId'] as int;
      typing[cid]= map['isTyping'] as bool;
      notifyListeners();
    });
    socket.socket?.on('presence:update', (d){
      final map=Map<String,dynamic>.from(d);
      presence[map['userId']]=map['online'];
      notifyListeners();
    });
    socket.socket?.on('message:read:update', (d){
      loadConversations();
    });
    socket.socket?.on('unread:update', (d){
      loadConversations();
    });
  }

  void disconnectSocket(){
    socket.disconnect();
    typing.clear();
  }

  Future<void> loadConversations() async {
    loading=true; notifyListeners();
    try{
      conversations = await api.getConversations();
    } catch(e){
      if (kDebugMode) print('loadConversations error $e');
    }
    loading=false; notifyListeners();
  }

  Future<void> search(String q) async {
    if(q.trim().isEmpty){ searchResults=[]; notifyListeners(); return; }
    try{
      searchResults = await api.searchUsers(q.trim());
    } catch(e){
      searchResults=[];
    }
    notifyListeners();
  }

  Future<int?> createConversation({int? pid, String? username}) async {
    final c = await api.createConversation(participantId: pid, username: username);
    await loadConversations();
    return c['id'] as int;
  }

  Future<void> loadMessages(int convId) async {
    try{
      final msgs = await api.getMessages(convId);
      messages[convId]=msgs;
      socket.joinConversation(convId);
      notifyListeners();
      // auto mark read on open if last message not from self
      if (msgs.isNotEmpty) {
        // delay slightly to ensure presence
        await Future.delayed(const Duration(milliseconds: 200));
        await markRead(convId);
      }
    } catch(e){
      if (kDebugMode) print('loadMessages error $e');
    }
  }

  void sendMessage(int convId, String content){
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    socket.sendMessage(convId, trimmed, (ack){
      if (ack is Map && ack['error']!=null) {
        if (kDebugMode) print('send error ${ack['error']}');
        return;
      }
      // ack will be duplicate of message:new — dedup handles it, so don't add here
      // Instead, add optimistically only if message:new hasn't arrived within 100ms,
      // but dedup ensures single insertion. Easiest: let message:new be source of truth.
      // For offline/slow, we still add here if not already present
      if (ack is Map) {
        try{
          final msg = m.Message.fromJson(Map<String,dynamic>.from(ack));
          final list = messages[convId] ??= [];
          if (!list.any((e)=>e.id==msg.id)) {
            list.add(msg);
            list.sort((a,b)=>a.createdAt.compareTo(b.createdAt));
            notifyListeners();
          }
        } catch(_){}
      }
    });
  }

  void setTyping(int convId, bool isTyping){
    if(isTyping) {
      socket.typingStart(convId);
    } else {
      socket.typingStop(convId);
    }
  }

  Future<void> markRead(int convId) async {
    final msgs = messages[convId];
    if(msgs==null||msgs.isEmpty) return;
    final lastId = msgs.last.id;
    try{
      await api.markRead(convId, lastId);
      socket.markRead(convId, lastId);
      await loadConversations();
    } catch(e){
      if (kDebugMode) print('markRead error $e');
    }
  }
}
