import 'package:flutter/material.dart';

class AppColors {
  static const Color background = Color(0xFF14171F);
  static const Color surface = Color(0xFF1E212A);
  static const Color accentBlue = Color(0xFF3D5AFE);
  static const Color accentGreen = Color(0xFF2D5A4C);
  static const Color accentOrange = Color(0xFFA04D3A);
  static const Color highlightGreen = Color(0xFF4CAF50);
  
  // Legacy mappings for compatibility
  static const Color electricBlue = Color(0xFF3D5AFE);
  static const Color limeGreen = Color(0xFF4CAF50);
  static const Color vibrantOrange = Color(0xFFA04D3A);
  static const Color pureBlack = Color(0xFF000000);
}

class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      primaryColor: AppColors.accentBlue,
      colorScheme: ColorScheme.dark(
        primary: AppColors.accentBlue,
        secondary: AppColors.highlightGreen,
        surface: AppColors.surface,
        error: AppColors.accentOrange,
      ),
      textTheme: const TextTheme(
        bodyMedium: TextStyle(color: Colors.white70),
        titleLarge: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
    );
  }
}
