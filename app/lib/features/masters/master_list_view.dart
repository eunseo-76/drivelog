import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 기준 정보 목록 화면 틀(설계서 29·30·39·40): ‹ 제목 · 개수, + 추가 버튼, 본문.
class MasterListScaffold extends StatelessWidget {
  const MasterListScaffold({
    super.key,
    required this.title,
    this.count,
    required this.onAdd,
    required this.body,
  });

  final String title;

  /// 제목 아래 개수. 예: 3대
  final String? count;
  final VoidCallback onAdd;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final count = this.count;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            if (count != null)
              Text(
                count,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
        actions: [
          _AddButton(onPressed: onAdd),
          const SizedBox(width: 16),
        ],
      ),
      body: SafeArea(child: body),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      child: const Text('+ 추가'),
    );
  }
}

/// 불러오는 중·실패·빈 목록을 처리하고, 사용 중인 것을 먼저, 사용 중지된 것을 맨 아래에 그린다.
class MasterRows<T> extends StatelessWidget {
  const MasterRows({
    super.key,
    required this.value,
    required this.onRetry,
    required this.isActive,
    required this.rowBuilder,
    this.header = const [],
    this.footer = const [],
  });

  final AsyncValue<List<T>> value;
  final VoidCallback onRetry;
  final bool Function(T) isActive;
  final Widget Function(T) rowBuilder;

  /// 목록 위·아래에 붙일 것. 예: 묶음 제목, + 공정 추가
  final List<Widget> header;
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    if (value.value case final items?) {
      final sorted = [
        ...items.where(isActive),
        ...items.where((item) => !isActive(item)),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...header,
          for (final item in sorted) rowBuilder(item),
          ...footer,
        ],
      );
    }
    if (value.hasError) {
      return Center(
        child: TextButton(
          onPressed: onRetry,
          child: const Text('목록을 불러오지 못했습니다. 다시 시도'),
        ),
      );
    }
    return const Padding(
      padding: EdgeInsets.all(32),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}
