import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 막대 칸 색: 바탕, 글자.
typedef BarColors = ({Color bg, Color text});

/// 막대 한 칸: 이름, 값, 색, 빗금 여부.
typedef BarPart = ({String label, int value, BarColors colors, bool hatched});

/// 값에 비례해 나눈 가로 막대(설계서 16, 17). 0인 칸은 뺀다.
class StackedBar extends StatelessWidget {
  const StackedBar({super.key, required this.parts, this.height = 24});

  final List<BarPart> parts;
  final double height;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final p in parts)
        if (p.value > 0) p,
    ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            for (final (index, part) in shown.indexed) ...[
              if (index > 0) const SizedBox(width: 2),
              Expanded(
                flex: part.value,
                child: _Part(part: part),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Part extends StatelessWidget {
  const _Part({required this.part});

  final BarPart part;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: part.hatched ? const HatchPainter() : null,
      child: Container(
        alignment: Alignment.center,
        color: part.hatched ? null : part.colors.bg,
        child: Text(
          part.label,
          maxLines: 1,
          overflow: TextOverflow.clip,
          softWrap: false,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: part.colors.text,
          ),
        ),
      ),
    );
  }
}

/// 빗금 칸: 공차 회색 바탕 + 흰 빗금(135°, 3px 간격).
class HatchPainter extends CustomPainter {
  const HatchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = AppColors.timeEmpty.bg,
    );
    final line = Paint()
      ..color = AppColors.textOnPrimary.withValues(alpha: 0.35)
      ..strokeWidth = 3 / 1.414;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var x = -size.height; x < size.width + size.height; x += 6) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), line);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(HatchPainter oldDelegate) => false;
}

/// 막대 아래 범례: "● 김기사 303km" 여러 개.
class BarLegend extends StatelessWidget {
  const BarLegend({super.key, required this.items});

  final List<({String text, Color color})> items;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        for (final item in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: item.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                item.text,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
