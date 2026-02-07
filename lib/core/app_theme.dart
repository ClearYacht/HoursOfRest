import 'package:flutter/material.dart';

class AppTheme {
  // Bridge / radar / chart-inspired neutrals (dark framing + light data surfaces)
  static const Color navy = Color(0xFF0B1B2A); // deep bridge housing
  static const Color panel = Color(0xFF10263A); // secondary dark panels

  static const Color surface = Color(0xFFF4F6F8); // chart paper
  static const Color surface2 = Color(0xFFFFFFFF); // cards
  static const Color divider = Color(0x1A0B1B2A); // thin rule lines

  // Semantic (use sparingly, like ECDIS warnings)
  static const Color danger = Color(0xFFB42318);
  static const Color dangerBg = Color(0xFFFFE6E4);

  static const Color warning = Color(0xFFB54708);
  static const Color warningBg = Color(0xFFFFF2D6);

  static const Color success = Color(0xFF027A48);
  static const Color successBg = Color(0xFFE6F4EC);

  static ThemeData build() {
    final base = ThemeData(useMaterial3: true);

    final scheme = const ColorScheme(
      brightness: Brightness.light,
      primary: navy,
      onPrimary: Colors.white,
      secondary: panel,
      onSecondary: Colors.white,
      error: danger,
      onError: Colors.white,
      surface: surface,
      onSurface: navy,
    );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,

      // AppBar = “radar frame”
      appBarTheme: const AppBarTheme(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),

      // Cards = “chart panels”
      cardTheme: const CardThemeData(
        color: surface2,
        elevation: 0,
        margin: EdgeInsets.zero,
      ),

      listTileTheme: const ListTileThemeData(
        iconColor: navy,
        textColor: navy,
        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      ),

      dividerTheme: const DividerThemeData(
        thickness: 1,
        color: divider,
        space: 1,
      ),

      textTheme: base.textTheme.copyWith(
        titleLarge: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: navy,
          letterSpacing: 0.2,
        ),
        titleMedium: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: navy,
        ),
        bodyMedium: const TextStyle(fontSize: 13, height: 1.25, color: navy),
        bodySmall: TextStyle(
          fontSize: 12,
          height: 1.25,
          color: navy.withOpacity(0.72),
        ),
      ),
    );
  }
}
