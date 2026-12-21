import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../widgets/auth_layout.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override State<RegisterScreen> createState()=>_RegisterScreenState();
}
class _RegisterScreenState extends State<RegisterScreen>{
  final _u=TextEditingController(), _e=TextEditingController(), _p=TextEditingController();
  bool _obscure=true;
  @override void dispose(){ _u.dispose(); _e.dispose(); _p.dispose(); super.dispose();}
  @override Widget build(BuildContext context){
    final auth=context.watch<AuthProvider>();
    return AuthLayout(
      title: 'Create account',
      subtitle: 'Start chatting with private, one-to-one messages',
      children: [
        TextField(controller: _u, decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.alternate_email))),
        const SizedBox(height: 14),
        TextField(controller: _e, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline))),
        const SizedBox(height: 14),
        TextField(controller: _p, obscureText: _obscure, decoration: InputDecoration(labelText: 'Password', prefixIcon: const Icon(Icons.lock_outline), suffixIcon: IconButton(icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility), onPressed: ()=>setState(()=>_obscure=!_obscure)))),
        if (auth.error!=null) ...[
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(12)), child: Row(children: [const Icon(Icons.error_outline, color: Colors.redAccent, size: 20), const SizedBox(width: 8), Expanded(child: Text(auth.error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)))]))
        ],
        const SizedBox(height: 16),
        AuthButton(loading: auth.loading, label: const Text('Create account'), onPressed: () async {
          final ok=await auth.register(_u.text.trim(), _e.text.trim(), _p.text);
          if(!context.mounted) return;
          if(ok){
            context.read<ChatProvider>().connectSocket(auth.token!);
            context.read<ChatProvider>().loadConversations();
            Navigator.pushReplacementNamed(context, '/home');
          } else {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(auth.error ?? 'Registration failed')));
          }
        }),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('Already have an account?', style: TextStyle(color: Colors.grey[600])),
          TextButton(onPressed: ()=>Navigator.pop(context), child: const Text('Sign in')),
        ]),
      ],
    );
  }
}