import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/features/analysis/analysis_card.dart';
import 'package:drivelog/features/analysis/analysis_models.dart';
import 'package:flutter/material.dart';

/// 처음에 보이는 근무 수. 나머지는 "n건 더 보기".
const _firstShown = 10;

/// 근무 목록(설계서 21): "근무 n건" + 근무 줄, 처음엔 10개만.
class ShiftList extends StatefulWidget {
  const ShiftList({super.key, required this.shifts, required this.onTap});

  final List<ShiftLine> shifts;
  final ValueChanged<ShiftLine> onTap;

  @override
  State<ShiftList> createState() => _ShiftListState();
}

class _ShiftListState extends State<ShiftList> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final shifts = widget.shifts;
    final shown = _all ? shifts : shifts.take(_firstShown).toList();
    final hidden = shifts.length - shown.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnalysisSectionTitle(text: '근무 ${formatNumber(shifts.length)}건'),
        const SizedBox(height: 6),
        for (final line in shown)
          ShiftListTile(line: line, onTap: () => widget.onTap(line)),
        if (hidden > 0)
          GestureDetector(
            onTap: () => setState(() => _all = true),
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.divider)),
              ),
              child: Text(
                '${formatNumber(hidden)}건 더 보기',
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 근무 한 줄: 날짜·구분·차량 | 시각 ›, 회차 띠, 회차·인수·인계·km, 물건 넘김.
class ShiftListTile extends StatelessWidget {
  const ShiftListTile({super.key, required this.line, required this.onTap});

  final ShiftLine line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final endedAt = line.endedAt;
    final time = endedAt == null
        ? '${formatTime(line.startedAt)}– 진행 중'
        : '${formatTime(line.startedAt)}–${formatTime(endedAt)}';
    final summary = [
      '${formatNumber(line.runCount)}회차',
      '인수·인계 ${formatNumber(line.cargoEventCount)}건',
      if (line.km case final km?) '${formatNumber(km)}km',
    ].join(' · ');

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: formatMonthDay(line.workDate),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      children: [
                        TextSpan(
                          text:
                              ' ${shiftTypeLabel(line.shiftType)} · '
                              '${line.vehicleName}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w400,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$time ›',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _RunStrip(line: line),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    summary,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textBody,
                    ),
                  ),
                ),
                if (line.handedOver) const _Tag(text: '물건 넘김'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 근무 시간 위에 회차를 검은 칸으로 놓은 띠. 진행 중이면 지금까지.
class _RunStrip extends StatelessWidget {
  const _RunStrip({required this.line});

  final ShiftLine line;

  @override
  Widget build(BuildContext context) {
    final start = line.startedAt;
    final end = line.endedAt ?? DateTime.now();
    final total = end.difference(start).inSeconds;
    double at(DateTime t) =>
        total <= 0 ? 0 : (t.difference(start).inSeconds / total).clamp(0, 1);

    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Container(
        height: 8,
        color: AppColors.fill,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return Stack(
              children: [
                for (final run in line.runs)
                  Positioned(
                    left: at(run.start) * width,
                    width: (at(run.end ?? end) - at(run.start)) * width,
                    top: 0,
                    bottom: 0,
                    child: const ColoredBox(color: AppColors.primary),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 11, color: AppColors.textBody),
      ),
    );
  }
}
