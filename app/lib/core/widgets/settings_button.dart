import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 설정 톱니바퀴. [onPressed]가 없으면 눌리지 않는다.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      icon: const Icon(Icons.settings_outlined, color: AppColors.textSecondary),
    );
  }
}
