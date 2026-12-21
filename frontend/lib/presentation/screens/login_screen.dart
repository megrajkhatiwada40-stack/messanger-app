import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../widgets/auth_layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override State<LoginScreen> createState()=>_LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen> {
  final _id=TextEditingController(), _pw=TextEditingController();
  bool _obscure=true;
  @override void dispose(){ _id.dispose(); _pw.dispose(); super.dispose();}
  @override Widget build(BuildContext context){
    final auth=context.watch<AuthProvider>();
    return AuthLayout(
      title: 'Welcome back',
      subtitle: 'Sign in to continue your conversations',
      children: [
        TextField(controller: _id, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email or Username', prefixIcon: Icon(Icons.person_outline))),
        const SizedBox(height: 14),
        TextField(controller: _pw, obscureText: _obscure, onSubmitted: (_)=>_submit(auth), decoration: InputDecoration(labelText: 'Password', prefixIcon: const Icon(Icons.lock_outline), suffixIcon: IconButton(icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility), onPressed: ()=>setState(()=>_obscure=!_obscure)))),
        if (auth.error!=null) ...[
          const SizedBox(height: 12),
          _ErrorBanner(auth.error!),
        ],
        const SizedBox(height: 16),
        AuthButton(loading: auth.loading, label: const Text('Sign in'), onPressed: ()=>_submit(auth)),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('New here?', style: TextStyle(color: Colors.grey[600])),
          TextButton(onPressed: ()=>Navigator.pushNamed(context, '/register'), child: const Text('Create account')),
        ]),
      ],
    );
  }
  Future<void> _submit(AuthProvider auth) async {
    final ok=await auth.login(_id.text.trim(), _pw.text);
    if(ok && mounted){
      context.read<ChatProvider>().connectSocket(auth.token!);
      context.read<ChatProvider>().loadConversations();
      Navigator.pushReplacementNamed(context, '/home');
    } else if(mounted){
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(auth.error ?? 'Login failed')));
    }
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner(this.message);
  @override Widget build(BuildContext context){
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(message, style: const TextStyle(color: Colors.redAccent, fontSize: 13))),
      ]),
    );
  }
}