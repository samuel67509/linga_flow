import 'package:flutter/material.dart';

/// Shared design tokens lifted from HomeScreen so every screen
/// stays visually consistent.
class AppColors {
  AppColors._();

  static const Color canvas = Color(0xFFF6F7FB);
  static const Color surface = Colors.white;
  static const Color line = Color(0xFFE9ECF3);

  static const Color ink = Color(0xFF141824);
  static const Color inkSoft = Color(0xFF5B6474);
  static const Color muted = Color(0xFF8A93A3);

  static const Color accent = Color(0xFF4F46E5);
  static const Color violet = Color(0xFF7C3AED);
  static const Color pink = Color(0xFFEC4899);
  static const Color accentSoft = Color(0xFFEEF0FF);
  static const Color mint = Color(0xFF0F9D76);
  static const Color mintSoft = Color(0xFFE7F6F0);
  static const Color amber = Color(0xFFD97706);
  static const Color amberSoft = Color(0xFFFDF3E3);

  // Destructive / error tone — used for validation errors and
  // destructive actions (Settings danger buttons, form error borders).
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerSoft = Color(0xFFFDECEC);

  static const double radius = 18;

  static const List<BoxShadow> cardShadow = [
    BoxShadow(
      color: Color(0x0F141824),
      blurRadius: 24,
      offset: Offset(0, 8),
    ),
  ];
}