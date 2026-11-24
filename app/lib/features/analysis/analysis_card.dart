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
/// [onTap]이 있으면 제목 오른쪽에 ›, 누르면 상세.
class AnalysisCard extends StatelessWidget {
  const AnalysisCard({
    super.key,
    required this.title,
    required this.children,
    this.onTap,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.fillStrong),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (onTap != null)
                  const Text(
                    '›',
                    style: TextStyle(fontSize: 18, color: AppColors.textMuted),
                  ),
              ],
            ),
            for (final child in children) ...[
              const SizedBox(height: 10),
              child,
            ],
          ],
        ),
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

/// 위아래 선 사이 숫자 칸 줄(설계서 21): "98 / 회차"가 칸마다, 칸 사이 세로선.
class StatStrip extends StatelessWidget {
  const StatStrip({super.key, required this.items});

  final List<({String value, String label})> items;

  @override
  Widget build(BuildContext context) {
    const line = BorderSide(color: AppColors.divider);
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: line, bottom: line),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, item) in items.indexed)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    border: index == 0 ? null : const Border(left: line),
                  ),
                  child: Column(
                    children: [
                      Text(
                        item.value,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        item.label,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 상세 화면 맨 위 큰 숫자: 왼쪽 "근무 시간 / 99시간", 오른쪽 작은 설명 두 줄.
class DetailHeadline extends StatelessWidget {
  const DetailHeadline({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.side,
  });

  final String label;
  final String value;
  final String unit;
  final String side;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              Text.rich(
                TextSpan(
                  text: value,
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    height: 1.2,
                  ),
                  children: [
                    TextSpan(
                      text: unit,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Text(
          side,
          textAlign: TextAlign.right,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
            height: 1.6,
          ),
        ),
      ],
    );
  }
}
