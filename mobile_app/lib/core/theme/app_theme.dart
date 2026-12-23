// lib/core/theme/app_theme.dart
import 'package:flutter/material.dart';

class AppColors {
  // Backgrounds — clean modern light mode (matches website)
  static const bg = Color(0xFFF8FAFC); // slate-50
  static const bgCard = Colors.white;
  static const bgSurface = Color(0xFFF1F5F9); // slate-100

  // Brand
  static const primary = Color(0xFF4F46E5); // indigo-600 exactly like web
  static const primaryLight = Color(0xFFEEF2FF); // indigo-50
  static const violet = Color(0xFF7C3AED);
  static const indigo = Color(0xFF4F46E5);

  // Text
  static const textPrimary = Color(0xFF0F172A); // slate-900
  static const textSecondary = Color(0xFF475569); // slate-600
  static const textMuted = Color(0xFF94A3B8); // slate-400

  // Status
  static const success = Color(0xFF10B981);
  static const warning = Color(0xFFF59E0B);
  static const error = Color(0xFFEF4444);
  static const info = Color(0xFF3B82F6);

  // Borders
  static const border = Color(0xFFE2E8F0); // slate-200
  static const borderFocus = Color(0xFF4F46E5);

  // Gradients
  static const gradientPrimary = LinearGradient(
    colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
  );
  static const gradientBg = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF8FAFC), Colors.white],
  );
  static const gradientBanner = LinearGradient(
    colors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFF6D28D9)],
  );

  // Semantic backgrounds (50s)
  static const indigoBg = Color(0xFFEEF2FF);
  static const emeraldBg = Color(0xFFECFDF5);
  static const amberBg = Color(0xFFFEF3C7);
  static const roseBg = Color(0xFFFEE2E2);
  static const shadow = Color(0x0A000000);
}

class AppTextStyles {
  static const _base = TextStyle(fontFamily: 'Inter', color: AppColors.textPrimary);

  static final h1 = _base.copyWith(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.5);
  static final h2 = _base.copyWith(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.3);
  static final h3 = _base.copyWith(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.2);
  static final h4 = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w600);
  static final bodyLg = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w400, height: 1.6);
  static final body = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w400, height: 1.5);
  static final bodySm = _base.copyWith(fontSize: 12, fontWeight: FontWeight.w400, height: 1.4);
  static final caption = _base.copyWith(fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 0.3);
  static final button = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.1);
  static final label = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textSecondary);
}

class AppTheme {
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.light(
      primary: AppColors.primary,
      secondary: AppColors.violet,
      surface: AppColors.bgCard,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: AppColors.textPrimary,
      error: AppColors.error,
    ),
    fontFamily: 'Inter',
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      elevation: 0,
      iconTheme: IconThemeData(color: AppColors.textPrimary),
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        color: AppColors.textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: AppTextStyles.button,
        elevation: 0,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.bgCard,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      hintStyle: AppTextStyles.body.copyWith(color: AppColors.textMuted),
      labelStyle: AppTextStyles.label,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1),
    cardTheme: CardTheme(
      color: AppColors.bgCard,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
  );

  static ThemeData get dark => light;
}
