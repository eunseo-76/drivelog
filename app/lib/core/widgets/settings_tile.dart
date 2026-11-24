import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 설정 한 줄. [onTap]이 없으면 회색으로 눌리지 않는다.
class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.label,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.showChevron = true,
  }) : isInfo = false;

  /// 누르지 않는 안내 줄. 예: 앱 버전 1.0.0
  const SettingsTile.info({super.key, required this.label, this.trailing})
    : subtitle = null,
      onTap = null,
      showChevron = false,
      isInfo = true;

  final String label;
  final String? subtitle;
  final VoidCallback? onTap;
  final String? trailing;
  final bool showChevron;
  final bool isInfo;

  @override
  Widget build(BuildContext context) {
    final color = onTap == null && !isInfo
        ? AppColors.textMuted
        : AppColors.textPrimary;
    final trailingColor = isInfo ? AppColors.textMuted : color;
    final subtitle = this.subtitle;
    return ListTile(
      onTap: onTap,
      enabled: onTap != null || isInfo,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      title: Text(label, style: TextStyle(fontSize: 16, color: color)),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailing case final text?)
            Text(text, style: TextStyle(fontSize: 14, color: trailingColor)),
          if (showChevron) Icon(Icons.chevron_right, color: color),
        ],
      ),
    );
  }
}

/// 설정 목록의 묶음 제목. 예: 기준 정보
class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
      child: Text(
        title,
        style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
      ),
    );
  }
}
