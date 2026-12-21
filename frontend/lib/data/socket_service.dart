import 'package:socket_io_client/socket_io_client.dart' as IO;

class SocketService {
  IO.Socket? socket;
  void connect(String token, String baseUrl) {
    socket?.disconnect();
    socket = IO.io(baseUrl, IO.OptionBuilder().setTransports(['websocket']).setAuth({'token': token}).enableAutoConnect().build());
    socket!.connect();
  }
  void disconnect(){
    socket?.disconnect();
    socket?.dispose();
    socket=null;
  }
  void joinConversation(int id)=>socket?.emit('join_conversation', id);
  void leaveConversation(int id)=>socket?.emit('leave_conversation', id);
  void sendMessage(int convId, String content, Function(dynamic) ack)=>socket?.emitWithAck('send_message', {'conversationId':convId,'content':content}, ack: ack);
  void typingStart(int convId)=>socket?.emit('typing:start', {'conversationId':convId});
  void typingStop(int convId)=>socket?.emit('typing:stop', {'conversationId':convId});
  void markRead(int convId, int lastId)=>socket?.emit('message:read', {'conversationId':convId,'lastReadMessageId':lastId});
}
