import 'package:flutter/material.dart';

abstract final class AppColors {
  static const background = Color(0xFFF4F6FB);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFEEF2FF);
  static const border = Color(0xFFE4E8F1);

  static const primary = Color(0xFF5B5FEF);
  static const primaryDark = Color(0xFF4347D9);
  static const accent = Color(0xFF22C55E);
  static const accentSoft = Color(0xFFD1FAE5);

  static const warning = Color(0xFFF59E0B);
  static const warningSoft = Color(0xFFFEF3C7);
  static const danger = Color(0xFFEF4444);
  static const dangerSoft = Color(0xFFFEE2E2);

  static const textPrimary = Color(0xFF111827);
  static const textSecondary = Color(0xFF6B7280);
  static const textMuted = Color(0xFF9CA3AF);

  static const gradientStart = Color(0xFF6366F1);
  static const gradientEnd = Color(0xFF8B5CF6);

  static const navBackground = Color(0xFFFFFFFF);

  static Color categoryColor(String category) {
    switch (category) {
      case 'Food':
        return const Color(0xFFF97316);
      case 'Transport':
        return const Color(0xFF3B82F6);
      case 'Shopping':
        return const Color(0xFFEC4899);
      case 'Bills':
        return const Color(0xFF8B5CF6);
      case 'Entertainment':
        return const Color(0xFF14B8A6);
      case 'Health':
        return const Color(0xFF10B981);
      case 'Transfer':
        return const Color(0xFF64748B);
      default:
        return const Color(0xFF6B7280);
    }
  }
}
