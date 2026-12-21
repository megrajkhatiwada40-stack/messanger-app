import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/api_service.dart';
import 'data/socket_service.dart';
import 'core/theme.dart';
import 'presentation/providers/auth_provider.dart';
import 'presentation/providers/chat_provider.dart';
import 'presentation/providers/story_provider.dart';
import 'presentation/screens/login_screen.dart';
import 'presentation/screens/register_screen.dart';
import 'presentation/screens/conversation_list_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = ApiService();
  await api.loadToken();
  final socket = SocketService();
  runApp(MyApp(api: api, socket: socket));
}

class MyApp extends StatelessWidget {
  final ApiService api;
  final SocketService socket;
  const MyApp({super.key, required this.api, required this.socket});
  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider(api)..tryAutoLogin(),
        ),
        ChangeNotifierProvider(create: (_) => ChatProvider(api, socket)),
        ChangeNotifierProvider(create: (_) => StoryProvider(api)),
      ],
      child: Consumer<AuthProvider>(
        builder: (context, auth, _) {
          // decide initial route after auto-login attempt
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'PrivateMessage',
            theme: AppTheme.light,
            // if already authed after splash, go to home, else login
            home: FutureBuilder(
              future: Future.delayed(const Duration(milliseconds: 300)),
              builder: (_, __) {
                // simple: if token and user exist, show home, else login
                if (auth.isAuth && auth.user != null)
                  return const ConversationListScreen();
                // still loading token? show splash then login
                if (auth.token != null && auth.user == null)
                  return const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  );
                return const LoginScreen();
              },
            ),
            routes: {
              '/login': (_) => const LoginScreen(),
              '/register': (_) => const RegisterScreen(),
              '/home': (_) => const ConversationListScreen(),
            },
          );
        },
      ),
    );
  }
}
