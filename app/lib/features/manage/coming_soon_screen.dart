import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 아직 만들지 않은 탭(현황, 분석)의 임시 화면.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), automaticallyImplyLeading: false),
      body: const Center(
        child: Text('준비 중', style: TextStyle(color: AppColors.textMuted)),
      ),
    );
  }
}
