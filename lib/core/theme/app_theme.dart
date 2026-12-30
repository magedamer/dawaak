import 'package:flutter/material.dart';

class AppColors {
  static const blue = Color(0xFF0B3D78);
  static const teal = Color(0xFF0E8F8F);
  static const mint = Color(0xFF7EE0D0);
  static const amber = Color(0xFFB7791F);
}

ThemeData appTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.blue, brightness: brightness).copyWith(
    primary: light ? AppColors.blue : const Color(0xFFA6C8FF),
    secondary: light ? AppColors.teal : AppColors.mint,
    surface: light ? const Color(0xFFF8FAFC) : const Color(0xFF0E141B),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Cairo',
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(backgroundColor: scheme.surface, scrolledUnderElevation: 0, centerTitle: false),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: light ? Colors.white : const Color(0xFF17202A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: light ? Colors.white : const Color(0xFF17202A),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
    ),
  );
}
