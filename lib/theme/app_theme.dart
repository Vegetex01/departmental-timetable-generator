import 'package:flutter/material.dart';

class AppColors {
  static const bg = Color(0xFF0F0B33);
  static const sidebar = Color(0xFF120E3B);
  static const panel = Color(0xFF1A1650);
  static const panelAlt = Color(0xFF241F66);
  static const line = Color(0xFF322D7A);
  static const text = Color(0xFFF1F0FF);
  static const muted = Color(0xFFB4B0E0);
  static const accent = Color(0xFF6D4AE8);
  static const blue = Color(0xFF2B5BF0);
  static const green = Color(0xFF0B8A5A);
  static const orange = Color(0xFFC2540A);
  static const danger = Color(0xFFFF8A8A);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.accent,
      secondary: AppColors.accent,
      surface: AppColors.panel,
      onSurface: AppColors.text,
    ),
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.sidebar,
      foregroundColor: AppColors.text,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.panelAlt,
      labelStyle: const TextStyle(color: AppColors.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    ),
  );
}

Color levelBg(int level) {
  switch (level) {
    case 100:
      return const Color(0xFF2A3F8F);
    case 200:
      return const Color(0xFF14573A);
    case 300:
      return const Color(0xFF7A4A0F);
    default:
      return const Color(0xFF4C2C94);
  }
}

Color levelBorder(int level) {
  switch (level) {
    case 100:
      return const Color(0xFF8FA8FF);
    case 200:
      return const Color(0xFF5FD39B);
    case 300:
      return const Color(0xFFF0B45C);
    default:
      return const Color(0xFFB99BFF);
  }
}
