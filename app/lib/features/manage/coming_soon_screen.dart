import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// 아직 만들지 않은 탭(현황, 분석)의 임시 화면.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({
    super.key,
    required this.title,
    this.links = const {},
  });

  final String title;

  /// 임시로 다른 화면에 가는 글자 버튼. {이름: 주소}
  final Map<String, String> links;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), automaticallyImplyLeading: false),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('준비 중', style: TextStyle(color: AppColors.textMuted)),
            for (final MapEntry(key: label, value: location) in links.entries)
              TextButton(
                onPressed: () => context.push(location),
                child: Text(label),
              ),
          ],
        ),
      ),
    );
  }
}
