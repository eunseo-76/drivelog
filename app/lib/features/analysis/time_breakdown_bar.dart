import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 막대 한 칸: 이름, 분, 색, 빗금 여부.
typedef TimePart = ({
  String label,
  int minutes,
  ({Color bg, Color text}) colors,
  bool hatched,
});

/// 근무 시간을 나눈 가로 막대(설계서 16). 칸 너비는 분에 비례, 0분인 칸은 뺀다.
class TimeBreakdownBar extends StatelessWidget {
  const TimeBreakdownBar({super.key, required this.parts});

  final List<TimePart> parts;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final p in parts)
        if (p.minutes > 0) p,
    ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 24,
        child: Row(
          children: [
            for (final (index, part) in shown.indexed) ...[
              if (index > 0) const SizedBox(width: 2),
              Expanded(
                flex: part.minutes,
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

  final TimePart part;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: part.hatched ? const _HatchPainter() : null,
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

/// 공차 칸: 회색 바탕 + 흰 빗금(135°, 3px 간격).
class _HatchPainter extends CustomPainter {
  const _HatchPainter();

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
  bool shouldRepaint(_HatchPainter oldDelegate) => false;
}
