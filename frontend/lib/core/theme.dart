import 'package:flutter/material.dart';

class AppColors {
  static const indigo = Color(0xFF4F46E5);
  static const indigoDark = Color(0xFF3730A3);
  static const indigoLight = Color(0xFFE0E7FF);
  static const teal = Color(0xFF14B8A6);
  static const tealLight = Color(0xFF99F6E4);
  static const bg = Color(0xFFF3F6FB);
  static const surface = Colors.white;
  static const text = Color(0xFF111827);
  static const textMuted = Color(0xFF6B7280);
  static const incomingBubble = Colors.white;
  static const online = Color(0xFF22C55E);
  static const chatBg = Color(0xFFF0F4FA);
}

class AppTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.indigo,
      primary: AppColors.indigo,
      secondary: AppColors.teal,
      surface: AppColors.surface,
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.bg,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bg,
        elevation: 0,
        centerTitle: false,
        foregroundColor: AppColors.text,
        titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.text),
        iconTheme: IconThemeData(color: AppColors.indigo),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(fontWeight: FontWeight.w800, color: AppColors.text),
        titleLarge: TextStyle(fontWeight: FontWeight.w700, color: AppColors.text),
        bodyMedium: TextStyle(color: AppColors.text),
        bodySmall: TextStyle(color: AppColors.textMuted),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: const TextStyle(color: AppColors.textMuted),
        prefixIconColor: AppColors.indigo,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.indigo, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.redAccent),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.indigo,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 0,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.indigo,
        foregroundColor: Colors.white,
        elevation: 4,
      ),
    );
  }
}

class AppGradients {
  static const auth = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.indigo, Color(0xFF7C3AED), AppColors.teal],
  );
  static const header = LinearGradient(
    colors: [AppColors.indigo, AppColors.indigoDark],
  );
}

class AppAvatar extends StatelessWidget {
  final String name;
  final double size;
  final bool showOnline;
  final bool online;
  const AppAvatar({super.key, required this.name, required this.size, this.showOnline = false, this.online = false});

  static const _palette = [
    AppColors.indigo, Color(0xFF7C3AED), AppColors.teal, Color(0xFF0EA5E9),
    Color(0xFFF97316), Color(0xFFDB2777), Color(0xFF10B981), Color(0xFF64748B),
  ];
  static Color colorFor(String s) {
    var h = 0;
    for (final c in s.codeUnits) { h = (h * 31 + c) & 0xffff; }
    return _palette[h % _palette.length];
  }

  @override Widget build(BuildContext context) {
    final letter = name.isNotEmpty ? name[0].toUpperCase() : '?';
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size, height: size,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [colorFor(name), colorFor(name).withValues(alpha: .75)],
            ),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(letter, style: TextStyle(color: Colors.white, fontSize: size * .42, fontWeight: FontWeight.w700)),
        ),
        if (showOnline)
          Positioned(
            right: size > 40 ? 1 : -1, bottom: size > 40 ? 1 : -1,
            child: Container(
              width: size > 40 ? 14 : 12, height: size > 40 ? 14 : 12,
              decoration: BoxDecoration(
                color: online ? AppColors.online : Colors.grey,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
              ),
            ),
          ),
      ],
    );
  }
}

BoxDecoration bubbleDecoration({required bool isMe, required bool isFirst, required bool isLast}) {
  const radius = 18.0;
  return BoxDecoration(
    color: isMe ? AppColors.indigo : AppColors.incomingBubble,
    borderRadius: BorderRadius.only(
      topLeft: Radius.circular(isFirst ? radius : 8),
      topRight: Radius.circular(isFirst ? radius : 8),
      bottomLeft: Radius.circular(isLast ? (isMe ? radius : 4) : 8),
      bottomRight: Radius.circular(isLast ? (isMe ? 4 : radius) : 8),
    ),
    boxShadow: [
      BoxShadow(
        color: isMe ? AppColors.indigo.withValues(alpha: .18) : Colors.black.withValues(alpha: .06),
        blurRadius: 8,
        offset: const Offset(0, 3),
      ),
    ],
  );
}