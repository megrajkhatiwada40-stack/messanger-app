import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:typed_data';
import 'models/user.dart';
import 'models/conversation.dart';
import 'models/message.dart';
import 'models/story.dart';

String _baseUrl() {
  const env = String.fromEnvironment('API_URL');
  if (env.isNotEmpty) return env;
  // Android emulator uses 10.0.2.2, iOS simulator/web/desktop use localhost
  return 'http://localhost:3000';
}

class ApiService {
  late final Dio dio;
  final storage = const FlutterSecureStorage();
  String? _token;

  ApiService() {
    dio = Dio(BaseOptions(baseUrl: _baseUrl()));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
      if (_token != null) {
        o.headers['Authorization'] = 'Bearer $_token';
      }
      h.next(o);
    }));
  }

  Future<void> setToken(String? t) async {
    _token = t;
    if (t == null) {
      await storage.delete(key: 'token');
    } else {
      await storage.write(key: 'token', value: t);
    }
  }

  Future<String?> loadToken() async {
    _token = await storage.read(key: 'token');
    return _token;
  }

  Future<Map<String,dynamic>> register(String username, String email, String password) async {
    final r = await dio.post('/api/auth/register', data: {'username':username,'email':email,'password':password});
    await setToken(r.data['token']);
    return r.data;
  }
  Future<Map<String,dynamic>> login(String emailOrUsername, String password) async {
    final r = await dio.post('/api/auth/login', data: {'emailOrUsername':emailOrUsername,'password':password});
    await setToken(r.data['token']);
    return r.data;
  }
  Future<Map<String,dynamic>> getMe() async {
    final r = await dio.get('/api/auth/me');
    return r.data;
  }
  Future<Map<String,dynamic>> updateProfile({String? username, String? email, String? currentPassword, String? newPassword}) async {
    final r = await dio.patch('/api/auth/me', data: {if(username!=null)'username':username, if(email!=null)'email':email, if(currentPassword!=null)'currentPassword':currentPassword, if(newPassword!=null)'newPassword':newPassword});
    return r.data;
  }
  Future<List<User>> searchUsers(String q) async {
    final r = await dio.get('/api/users/search', queryParameters: {'q':q});
    return (r.data as List).map((e)=>User.fromJson(e)).toList();
  }
  Future<List<Conversation>> getConversations() async {
    final r = await dio.get('/api/conversations');
    return (r.data as List).map((e)=>Conversation.fromJson(e)).toList();
  }
  Future<Map<String,dynamic>> createConversation({int? participantId, String? username}) async {
    final r = await dio.post('/api/conversations', data: {if(participantId!=null)'participantId':participantId, if(username!=null)'username':username});
    return r.data;
  }
  Future<List<Message>> getMessages(int convId) async {
    final r = await dio.get('/api/conversations/$convId/messages');
    return (r.data as List).map((e)=>Message.fromJson(e)).toList();
  }
  Future<void> markRead(int convId, int lastId) async {
    await dio.patch('/api/conversations/$convId/read', data: {'lastReadMessageId':lastId});
  }
  Future<Map<String,dynamic>> createStory(String content) async {
    final r = await dio.post('/api/stories', data: {'content': content});
    return r.data;
  }
  Future<Map<String,dynamic>> createStoryMedia(Uint8List bytes, String filename, String type) async {
    final fd = FormData.fromMap({
      'type': type,
      'file': MultipartFile.fromBytes(bytes, filename: filename),
    });
    final r = await dio.post('/api/stories', data: fd);
    return r.data;
  }
  String resolveMediaUrl(String url) {
    if (url.startsWith('http')) return url;
    return '${_baseUrl()}$url';
  }
  Future<List<StoryFeedItem>> getStoryFeed() async {
    final r = await dio.get('/api/stories/feed');
    return (r.data['items'] as List).map((e)=>StoryFeedItem.fromJson(Map<String,dynamic>.from(e))).toList();
  }
  Future<Map<String,dynamic>> viewStory(int id) async {
    final r = await dio.get('/api/stories/$id');
    return r.data;
  }
  Future<void> deleteStory(int id) async {
    await dio.delete('/api/stories/$id');
  }
}
