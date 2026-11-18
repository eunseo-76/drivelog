import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    return const IconButton(
      onPressed: null,
      icon: Icon(Icons.settings_outlined, color: AppColors.textSecondary),
    );
  }
}
