import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 탭 맨 위 합계 한 줄. 예: "4명 · 근무 32회 · 327시간".
class AnalysisTotalLine extends StatelessWidget {
  const AnalysisTotalLine({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
    );
  }
}

/// 기사·차량 카드 틀: 테두리 상자 안에 굵은 제목과 줄들을 10 간격으로.
class AnalysisCard extends StatelessWidget {
  const AnalysisCard({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.fillStrong),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          for (final child in children) ...[const SizedBox(height: 10), child],
        ],
      ),
    );
  }
}

/// 큰 숫자 + 단위 + 옆 설명. 예: "99시간  9일 · 야간".
class BigNumberLine extends StatelessWidget {
  const BigNumberLine({
    super.key,
    required this.value,
    required this.unit,
    required this.detail,
  });

  final String value;
  final String unit;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text.rich(
          TextSpan(
            text: value,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              height: 1,
            ),
            children: [
              TextSpan(
                text: unit,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          detail,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

/// 카드 아래 회색 한 줄. 예: "98회차 · 인수·인계 224건".
class CardFootnote extends StatelessWidget {
  const CardFootnote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 13, color: AppColors.textBody),
    );
  }
}

/// 상세 화면의 칸 제목. 예: "품목·공정별".
class AnalysisSectionTitle extends StatelessWidget {
  const AnalysisSectionTitle({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    );
  }
}
