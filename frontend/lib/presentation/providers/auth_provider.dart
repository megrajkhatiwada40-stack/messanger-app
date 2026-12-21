import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../../data/api_service.dart';
import '../../data/models/user.dart';

String _dioMsg(Object e) {
  if (e is DioException) {
    final d = e.response?.data;
    if (d is Map && d['error'] != null) return d['error'].toString();
    return e.message ?? 'Network error';
  }
  return e.toString();
}

class AuthProvider extends ChangeNotifier {
  final ApiService api;
  User? user;
  String? token;
  bool loading=false;
  String? error;
  AuthProvider(this.api);
  bool get isAuth => token!=null;

  Future<void> tryAutoLogin() async {
    token = await api.loadToken();
    if (token != null) {
      try {
        final me = await api.getMe();
        user = User(id: me['id'], username: me['username'], email: me['email']);
      } catch (_) {
        // token invalid/expired
        await api.setToken(null);
        token = null;
      }
    }
    notifyListeners();
  }

  Future<bool> register(String u,String e,String p) async {
    try{
      loading=true; error=null; notifyListeners();
      final r=await api.register(u,e,p);
      user=User(id:r['user']['id'], username:r['user']['username'], email:r['user']['email']);
      token=r['token'];
      loading=false; notifyListeners(); return true;
    } catch(err){
      error=_dioMsg(err); loading=false; notifyListeners(); return false;
    }
  }
  Future<bool> login(String eu,String p) async {
    try{
      loading=true; error=null; notifyListeners();
      final r=await api.login(eu,p);
      user=User(id:r['user']['id'], username:r['user']['username'], email:r['user']['email']);
      token=r['token'];
      loading=false; notifyListeners(); return true;
    } catch(err){
      error=_dioMsg(err); loading=false; notifyListeners(); return false;
    }
  }
  Future<void> logout() async { await api.setToken(null); token=null; user=null; notifyListeners(); }

  Future<bool> updateProfile({String? username, String? email, String? currentPassword, String? newPassword}) async {
    try{
      error=null; notifyListeners();
      final r=await api.updateProfile(username: username, email: email, currentPassword: currentPassword, newPassword: newPassword);
      user=User(id:r['id'], username:r['username'], email:r['email']);
      notifyListeners();
      return true;
    } catch(err){
      error=_dioMsg(err); notifyListeners(); return false;
    }
  }
}
