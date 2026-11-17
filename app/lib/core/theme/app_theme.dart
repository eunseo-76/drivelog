import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 앱 전체 테마. Flutter 기본 위젯이 AppColors를 쓰게 함.
abstract final class AppTheme {
  static final light = ThemeData(
    colorScheme: const ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: AppColors.textOnPrimary,
      surface: AppColors.background,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.border,
      outlineVariant: AppColors.divider,
      error: AppColors.error,
    ),
    scaffoldBackgroundColor: AppColors.background,
  );
}
