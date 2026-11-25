import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 이름 첫 글자 동그라미. 예: 계정 고르기, PIN 입력, 설정
class NameAvatar extends StatelessWidget {
  const NameAvatar({super.key, required this.name, this.size = 44});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primary,
      ),
      child: Text(
        name.isEmpty ? '' : name.characters.first,
        style: TextStyle(
          fontSize: size * 0.4,
          fontWeight: FontWeight.w700,
          color: AppColors.textOnPrimary,
        ),
      ),
    );
  }
}
