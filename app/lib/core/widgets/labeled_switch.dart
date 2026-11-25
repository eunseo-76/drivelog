import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 제목·설명이 붙은 스위치 줄. 예: 사용 중, 제품
class LabeledSwitch extends StatelessWidget {
  const LabeledSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.description,
    this.errorText,
  });

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? description;

  /// 줄 아래 빨간 안내. 예: 근무 중인 차량은 사용 중지할 수 없습니다.
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final description = this.description;
    final errorText = this.errorText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (description != null)
                      Text(
                        description,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                activeTrackColor: AppColors.primary,
                inactiveTrackColor: AppColors.borderSoft,
                thumbColor: const WidgetStatePropertyAll(AppColors.background),
                trackOutlineColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
              ),
            ],
          ),
        ),
        if (errorText != null)
          Text(
            errorText,
            style: const TextStyle(fontSize: 13, color: AppColors.error),
          ),
      ],
    );
  }
}
