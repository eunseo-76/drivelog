import 'dart:async';

import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:drivelog/core/widgets/submit_button.dart';
import 'package:drivelog/features/cargo/cargo_repository.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:drivelog/features/shift/shift_models.dart';
import 'package:drivelog/features/shift/shift_repository.dart';
import 'package:drivelog/features/shift/shift_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// 근무 종료(설계서 11). 종료 계기판 km를 넣고 근무를 끝낸다.
class ShiftEndScreen extends ConsumerStatefulWidget {
  const ShiftEndScreen({super.key});

  @override
  ConsumerState<ShiftEndScreen> createState() => _ShiftEndScreenState();
}

class _ShiftEndScreenState extends ConsumerState<ShiftEndScreen> {
  final _kmController = TextEditingController();
  late DateTime _now;
  late final Timer _timer;
  DateTime? _endedAt;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      if (now.minute != _now.minute) setState(() => _now = now);
    });
    _kmController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    _kmController.dispose();
    super.dispose();
  }

  Future<void> _submit(Shift shift) async {
    final km = int.tryParse(_kmController.text);
    if (km == null) {
      setState(() => _error = '종료 km를 입력하세요.');
      return;
    }
    if (km < shift.startKm) {
      setState(() => _error = '출발 ${formatNumber(shift.startKm)}km보다 작습니다.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(shiftRepositoryProvider)
          .end(
            shiftId: shift.id,
            endedAt: _endedAt ??= DateTime.now(),
            endKm: km,
          );
      await _leave();
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.hasCode('shift_already_ended')) {
        await _leave();
        return;
      }
      setState(() => _error = _messageFor(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// 근무가 끝났으니 새 상태를 받고 근무 시작 화면으로 간다.
  Future<void> _leave() async {
    ref.invalidate(vehiclesProvider);
    ref.invalidate(currentShiftProvider);
    await ref.read(currentShiftProvider.future);
    if (!mounted) return;
    context.go('/shift/start');
  }

  String _messageFor(ApiError error) {
    if (error.kind == ApiErrorKind.network) {
      return '서버에 연결할 수 없습니다. 다시 눌러 주세요.';
    }
    if (error.hasCode('end_km_below_start')) {
      return '종료 km가 출발 km보다 작습니다.';
    }
    return '잠시 후 다시 시도해 주세요.';
  }

  @override
  Widget build(BuildContext context) {
    final shift = ref.watch(currentShiftProvider).value;
    final vehicles = ref.watch(vehiclesProvider).value ?? const <Vehicle>[];
    if (shift == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final vehicle = vehicles.where((v) => v.id == shift.vehicleId).firstOrNull;
    final km = int.tryParse(_kmController.text);
    final driven = km != null && km >= shift.startKm
        ? ' · 오늘 ${formatNumber(km - shift.startKm)}km'
        : '';

    return Scaffold(
      appBar: AppBar(title: const Text('근무 종료')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                [
                  '${DateFormat('yyyy년 M월 d일').format(shift.workDate)} '
                      '${shift.shiftType == 'day' ? '주간' : '야간'}',
                  if (vehicle != null) '${vehicle.modelName} ${vehicle.name}',
                  '${formatTime(shift.startedAt)} 시작',
                ].join(' · '),
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              const _SummaryRow(),
              const SizedBox(height: 24),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LabeledField(
                        label: '종료 계기판 km',
                        controller: _kmController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '출발 ${formatNumber(shift.startKm)}km$driven',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SubmitButton(
                label: _loading
                    ? '끝내는 중…'
                    : '근무 종료 · ${formatTime(_endedAt ?? _now)}',
                onPressed: _loading ? null : () => _submit(shift),
                error: _error,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 오늘 한 일: 회차, 인수, 인계, 제품 LOT.
class _SummaryRow extends ConsumerWidget {
  const _SummaryRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(shiftProgressProvider).value;
    final cargos = ref.watch(shiftCargosProvider).value;
    if (progress == null || cargos == null) return const SizedBox(height: 72);
    final summary = ShiftSummary.from(progress, cargos);
    return Row(
      children: [
        _SummaryCell(value: formatNumber(summary.runs), label: '회차'),
        const SizedBox(width: 8),
        _SummaryCell(value: '${formatNumber(summary.pickups)}건', label: '인수'),
        const SizedBox(width: 8),
        _SummaryCell(value: '${formatNumber(summary.dropoffs)}건', label: '인계'),
        const SizedBox(width: 8),
        _SummaryCell(value: formatNumber(summary.productLots), label: '제품 LOT'),
      ],
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.fill,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
