import 'dart:async';

import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:drivelog/core/widgets/settings_button.dart';
import 'package:drivelog/core/widgets/submit_button.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:drivelog/features/shift/base_picker.dart';
import 'package:drivelog/features/shift/shift_models.dart';
import 'package:drivelog/features/shift/shift_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

/// 근무 시작. 오늘 탈 차, (기지가 2곳 이상이면) 출발 기지, 출발 계기판 km 넣는다.
class ShiftStartScreen extends ConsumerStatefulWidget {
  const ShiftStartScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _ShiftStartScreenState();
}

class _ShiftStartScreenState extends ConsumerState<ShiftStartScreen> {
  final _kmController = TextEditingController();
  Vehicle? _selected;

  /// 고른 출발 기지. 기지가 1곳이면 쓰지 않는다(자동).
  Place? _base;

  final _shiftId = const Uuid().v4();
  final _stopId = const Uuid().v4();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _kmController.dispose();
    super.dispose();
  }

  void _select(Vehicle vehicle) {
    setState(() {
      _selected = vehicle;
      _kmController.text = vehicle.lastEndKm?.toString() ?? '';
    });
  }

  String? _lastEndKmText() {
    final vehicle = _selected;
    final km = vehicle?.lastEndKm;
    if (vehicle == null || km == null) return null;
    final formatted = formatNumber(km);
    return '${vehicle.modelName} ${vehicle.name} 지난 종료 ${formatted}km';
  }

  Future<void> _submit() async {
    final vehicle = _selected;
    final km = int.tryParse(_kmController.text);
    if (vehicle == null) return;
    if (km == null) {
      setState(() => _error = '출발 km를 입력하세요.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bases = await ref.read(basesProvider.future);
      if (!mounted) return;
      final base = bases.length == 1 ? bases.single : _base;
      if (base == null) {
        setState(() => _error = '기지가 등록되어 있지 않습니다. 관리자에게 문의하세요.');
        return;
      }
      final repository = ref.read(shiftRepositoryProvider);
      final shift = await repository.start(
        id: _shiftId,
        vehicleId: vehicle.id,
        startedAt: DateTime.now(),
        startKm: km,
      );
      await repository.arriveAtBase(id: _stopId, shift: shift, base: base);
      if (!mounted) return;
      ref.invalidate(currentShiftProvider);
      context.go('/shift/home');
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.hasCode('shift_overlap')) {
        ref.invalidate(vehiclesProvider);
        _selected = null;
        _kmController.clear();
      }
      setState(() => _error = _messageFor(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _messageFor(ApiError error) {
    if (error.kind == ApiErrorKind.network) {
      return '서버에 연결할 수 없습니다. 다시 눌러 주세요.';
    }
    if (error.hasCode('shift_overlap')) {
      return '다른 기사가 이 차로 근무 중입니다. 다른 차를 골라 주세요.';
    }
    if (error.hasCode('open_shift_exists')) {
      return '이미 진행 중인 근무가 있습니다.';
    }
    return '잠시 후 다시 시도해 주세요.';
  }

  @override
  Widget build(BuildContext context) {
    final vehicles = ref.watch(vehiclesProvider);
    final bases = ref.watch(basesProvider).value ?? const <Place>[];
    final choosingBase = bases.length > 1;
    final name = ref.watch(currentAccountProvider)?.user.name ?? '';
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _DriverHeader(name: name),
              const SizedBox(height: 4),
              const _Clock(),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        '오늘 탈 차',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      switch (vehicles) {
                        AsyncData(:final value) => _VehicleGrid(
                          vehicles: value,
                          selected: _selected,
                          onSelect: _select,
                        ),
                        AsyncError() => const Text('차량 목록을 불러오지 못했습니다.'),
                        _ => const Center(child: CircularProgressIndicator()),
                      },
                      if (choosingBase) ...[
                        const SizedBox(height: 20),
                        BasePicker(
                          bases: bases,
                          selectedId: _base?.id,
                          onSelect: (base) => setState(() => _base = base),
                        ),
                      ],
                      const SizedBox(height: 20),
                      LabeledField(
                        label: '출발 계기판 km',
                        trailingText: _lastEndKmText(),
                        controller: _kmController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SubmitButton(
                label: _loading ? '시작하는 중…' : '근무 시작',
                onPressed:
                    _selected == null ||
                        (choosingBase && _base == null) ||
                        _loading
                    ? null
                    : _submit,
                error: _error,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VehicleGrid extends StatelessWidget {
  const _VehicleGrid({
    required this.vehicles,
    required this.selected,
    required this.onSelect,
  });

  final List<Vehicle> vehicles;
  final Vehicle? selected;
  final ValueChanged<Vehicle> onSelect;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisExtent: 96,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: vehicles.length,
      itemBuilder: (context, index) {
        final vehicle = vehicles[index];
        return _VehicleCard(
          vehicle: vehicle,
          selected: vehicle.id == selected?.id,
          onTap: () => onSelect(vehicle),
        );
      },
    );
  }
}

/// 차량 카드. 고르면 검정, 다른 기사가 근무 중이면 못 고른다.
class _VehicleCard extends StatelessWidget {
  const _VehicleCard({
    required this.vehicle,
    required this.selected,
    required this.onTap,
  });

  final Vehicle vehicle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.textOnPrimary : AppColors.textPrimary;
    return Material(
      color: selected ? AppColors.primary : AppColors.fill,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: vehicle.inUse ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                vehicle.modelName,
                style: TextStyle(fontSize: 12, color: color),
              ),
              Text(
                vehicle.name,
                style: TextStyle(
                  fontSize: 28,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              Text(
                vehicle.inUse ? '사용 중' : '비어 있음',
                style: TextStyle(
                  fontSize: 11,
                  color: vehicle.inUse ? AppColors.error : color,
                  fontWeight: vehicle.inUse ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 맨 위 줄. 로그인한 기사, 다른 기사로 로그인, 설정.
class _DriverHeader extends StatelessWidget {
  const _DriverHeader({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 15,
          backgroundColor: AppColors.primary,
          child: Text(
            name.isEmpty ? '' : name.characters.first,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textOnPrimary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          name,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () => context.push('/login'),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text(
              '다른 기사로 로그인',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
        const Spacer(),
        SettingsButton(onPressed: () => context.push('/settings')),
      ],
    );
  }
}

/// 오늘 날짜와 지금 시각. 1분마다 바뀐다.
class _Clock extends ConsumerStatefulWidget {
  const _Clock();

  @override
  ConsumerState<_Clock> createState() => _ClockState();
}

class _ClockState extends ConsumerState<_Clock> {
  late DateTime _now;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      if (now.minute != _now.minute) setState(() => _now = now);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    final dayStart = settings?['day_shift_start'];
    final nightStart = settings?['night_shift_start'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
            children: [
              TextSpan(text: '${DateFormat('yyyy년 M월 d일').format(_now)} '),
              TextSpan(
                text: formatTime(_now),
                style: const TextStyle(fontSize: 22, letterSpacing: 0),
              ),
            ],
          ),
        ),
        if (dayStart != null && nightStart != null) ...[
          const SizedBox(height: 6),
          _ShiftTypeChip(
            isDay: isDayShift(_now, dayStart: dayStart, nightStart: nightStart),
          ),
        ],
      ],
    );
  }
}

/// 주간·야간 칩
class _ShiftTypeChip extends StatelessWidget {
  const _ShiftTypeChip({required this.isDay});

  final bool isDay;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          isDay ? '주간 근무' : '야간 근무',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textOnPrimary,
          ),
        ),
      ),
    );
  }
}
