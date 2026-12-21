import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../providers/auth_provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override State<ProfileScreen> createState()=>_ProfileScreenState();
}
class _ProfileScreenState extends State<ProfileScreen>{
  late final TextEditingController _u, _e, _cur, _new, _confirm;
  @override void initState(){
    super.initState();
    final me=context.read<AuthProvider>().user;
    _u=TextEditingController(text: me?.username ?? '');
    _e=TextEditingController(text: me?.email ?? '');
    _cur=TextEditingController(); _new=TextEditingController(); _confirm=TextEditingController();
  }
  @override void dispose(){ _u.dispose(); _e.dispose(); _cur.dispose(); _new.dispose(); _confirm.dispose(); super.dispose();}

  Future<void> _saveProfile(AuthProvider auth) async {
    FocusScope.of(context).unfocus();
    final messenger = ScaffoldMessenger.of(context);
    final newPw=_new.text.trim();
    final curPw=_cur.text.trim();
    if(newPw.isNotEmpty){
      if(newPw.length<6){ auth.error='Password must be at least 6 characters'; setState((){}); return; }
      if(newPw!=_confirm.text.trim()){ auth.error='New passwords do not match'; setState((){}); return; }
      if(curPw.isEmpty){ auth.error='Enter your current password to change it'; setState((){}); return; }
    }
    final ok=await auth.updateProfile(
      username: _u.text.trim()!=auth.user?.username ? _u.text.trim() : null,
      email: _e.text.trim()!=auth.user?.email ? _e.text.trim() : null,
      currentPassword: newPw.isNotEmpty ? curPw : null,
      newPassword: newPw.isNotEmpty ? newPw : null,
    );
    if(!context.mounted) return;
    if(ok){
      _cur.clear(); _new.clear(); _confirm.clear();
      messenger.showSnackBar(const SnackBar(content: Text('Profile updated')));
    }
  }

  @override Widget build(BuildContext context){
    final auth=context.watch<AuthProvider>();
    final me=auth.user;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(child: AppAvatar(name: me?.username ?? '', size: 84)),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .05), blurRadius: 10, offset: const Offset(0, 3))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Account details', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text)),
              const SizedBox(height: 16),
              TextField(controller: _u, decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.alternate_email))),
              const SizedBox(height: 14),
              TextField(controller: _e, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline))),
            ]),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .05), blurRadius: 10, offset: const Offset(0, 3))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Change password', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text)),
              const SizedBox(height: 4),
              const Text('Leave blank to keep your current password', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
              const SizedBox(height: 16),
              TextField(controller: _cur, obscureText: true, decoration: const InputDecoration(labelText: 'Current password', prefixIcon: Icon(Icons.lock_outline))),
              const SizedBox(height: 14),
              TextField(controller: _new, obscureText: true, decoration: const InputDecoration(labelText: 'New password', prefixIcon: Icon(Icons.lock_reset))),
              const SizedBox(height: 14),
              TextField(controller: _confirm, obscureText: true, decoration: const InputDecoration(labelText: 'Confirm new password', prefixIcon: Icon(Icons.lock_reset))),
            ]),
          ),
          if(auth.error!=null) ...[
            const SizedBox(height: 16),
            Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(12)), child: Row(children: [const Icon(Icons.error_outline, color: Colors.redAccent, size: 20), const SizedBox(width: 8), Expanded(child: Text(auth.error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)))])),
          ],
          const SizedBox(height: 20),
          auth.loading
            ? const SizedBox(height: 54, child: Center(child: CircularProgressIndicator(color: AppColors.indigo)))
            : ElevatedButton(onPressed: ()=> _saveProfile(auth), child: const Text('Save changes')),
        ],
      ),
    );
  }
}