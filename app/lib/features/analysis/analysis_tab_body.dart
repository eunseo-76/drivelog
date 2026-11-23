import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 분석 탭 내용의 공통 틀: 불러오는 중, 실패 시 다시 시도, 아래로 당겨 새로 받기.
class AnalysisTabBody<T> extends ConsumerWidget {
  const AnalysisTabBody({
    super.key,
    required this.provider,
    required this.builder,
  });

  final FutureProvider<T> provider;
  final List<Widget> Function(T value) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(provider)) {
      AsyncData(:final value) => RefreshIndicator(
        onRefresh: () => ref.refresh(provider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          children: builder(value),
        ),
      ),
      AsyncError() => Center(
        child: TextButton(
          onPressed: () => ref.invalidate(provider),
          child: const Text('분석을 불러오지 못했습니다. 다시 시도'),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

/// 기간·차량에 맞는 기록이 없을 때.
class AnalysisEmpty extends StatelessWidget {
  const AnalysisEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 40),
      child: Center(
        child: Text('기록이 없습니다.', style: TextStyle(color: AppColors.textMuted)),
      ),
    );
  }
}
