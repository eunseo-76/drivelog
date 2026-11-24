import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/features/analysis/analysis_card.dart';
import 'package:drivelog/features/analysis/analysis_models.dart';
import 'package:flutter/material.dart';

/// 운행기록부(설계서 22): 날짜 | 기사 | 시작 | 종료 | 주행, 맨 아래 합계. 줄을 누르면 그 근무.
/// 합계의 시작·종료는 처음 시작 km와 마지막 종료 km, 주행은 근무별 주행의 합.
class OdometerTable extends StatelessWidget {
  const OdometerTable({super.key, required this.lines, required this.onTap});

  /// 최근 순.
  final List<OdometerLine> lines;
  final ValueChanged<OdometerLine> onTap;

  @override
  Widget build(BuildContext context) {
    const header = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: AppColors.textSecondary,
    );
    final endKms = [for (final l in lines) ?l.endKm];
    final total = lines.fold(0, (sum, l) => sum + (l.km ?? 0));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AnalysisSectionTitle(text: '운행기록부'),
        const SizedBox(height: 12),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.borderSoft),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: AppColors.fill,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: const _Cells(
                  date: Text('날짜', style: header),
                  driver: Text('기사', style: header),
                  start: Text('시작', textAlign: TextAlign.right, style: header),
                  end: Text('종료', textAlign: TextAlign.right, style: header),
                  km: Text('주행', textAlign: TextAlign.right, style: header),
                ),
              ),
              for (final line in lines)
                _Row(
                  onTap: () => onTap(line),
                  child: _LineCells(line: line),
                ),
              if (lines.isNotEmpty)
                _Row(
                  child: _Cells(
                    date: const Text(
                      '합계',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    driver: Text('${formatNumber(lines.length)}회'),
                    start: _Km(lines.last.startKm),
                    end: endKms.isEmpty ? const _Km(null) : _Km(endKms.first),
                    km: Text(
                      formatNumber(total),
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 줄 틀: 위 선, 높이 44 이상, 글자 13.
class _Row extends StatelessWidget {
  const _Row({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.centerLeft,
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
          child: child,
        ),
      ),
    );
  }
}

class _LineCells extends StatelessWidget {
  const _LineCells({required this.line});

  final OdometerLine line;

  @override
  Widget build(BuildContext context) {
    final km = line.km;
    return _Cells(
      date: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${line.workDate.month}/${line.workDate.day}',
            style: const TextStyle(fontWeight: FontWeight.w500, height: 1.3),
          ),
          Text(
            shiftTypeLabel(line.shiftType),
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textMuted,
              height: 1.3,
            ),
          ),
        ],
      ),
      driver: Text(line.driverName, overflow: TextOverflow.ellipsis),
      start: _Km(line.startKm),
      end: _Km(line.endKm),
      km: Text(
        km == null ? '진행 중' : '${formatNumber(km)}km',
        textAlign: TextAlign.right,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: km == null ? 11 : 13,
        ),
      ),
    );
  }
}

/// 계기판 숫자. 없으면 "–".
class _Km extends StatelessWidget {
  const _Km(this.km);

  final int? km;

  @override
  Widget build(BuildContext context) {
    final km = this.km;
    return Text(
      km == null ? '–' : formatNumber(km),
      textAlign: TextAlign.right,
      style: const TextStyle(color: AppColors.textSecondary),
    );
  }
}

/// 칸 나눔: 58 | 나머지 | 60 | 60 | 46.
class _Cells extends StatelessWidget {
  const _Cells({
    required this.date,
    required this.driver,
    required this.start,
    required this.end,
    required this.km,
  });

  final Widget date;
  final Widget driver;
  final Widget start;
  final Widget end;
  final Widget km;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 58, child: date),
        const SizedBox(width: 4),
        Expanded(child: driver),
        const SizedBox(width: 4),
        SizedBox(width: 60, child: start),
        const SizedBox(width: 4),
        SizedBox(width: 60, child: end),
        const SizedBox(width: 4),
        SizedBox(width: 46, child: km),
      ],
    );
  }
}
