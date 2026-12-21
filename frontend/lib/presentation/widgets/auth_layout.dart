import 'package:flutter/material.dart';
import '../../core/theme.dart';

class AuthLayout extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;
  const AuthLayout({super.key, required this.title, required this.subtitle, required this.children});

  @override Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.auth),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) => Opacity(
                    opacity: value,
                    child: Transform.translate(offset: Offset(0, 24 * (1 - value)), child: child),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .96),
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: .2), blurRadius: 32, offset: const Offset(0, 12)),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 64, height: 64,
                            decoration: BoxDecoration(gradient: AppGradients.header, shape: BoxShape.circle),
                            child: const Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 32),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
                        const SizedBox(height: 4),
                        Text(subtitle, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 24),
                        ...children,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthButton extends StatelessWidget {
  final Widget label;
  final VoidCallback? onPressed;
  final bool loading;
  const AuthButton({super.key, required this.label, required this.onPressed, this.loading = false});
  @override Widget build(BuildContext context) {
    return loading
        ? const SizedBox(height: 54, child: Center(child: CircularProgressIndicator(color: Colors.white)))
        : ElevatedButton(onPressed: onPressed, child: label);
  }
}