import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:drivelog/core/widgets/primary_button.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:drivelog/features/shift/shift_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

/// 근무 시작. 오늘 탈 차, 출발 계기판 km 넣는다.
class ShiftStartScreen extends ConsumerStatefulWidget {
  const ShiftStartScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _ShiftStartScreenState();
}

class _ShiftStartScreenState extends ConsumerState<ShiftStartScreen> {
  final _kmController = TextEditingController();
  Vehicle? _selected;

  final _shiftId = const Uuid().v4();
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
    final formatted = NumberFormat('#,###').format(km);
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
      await ref
          .read(shiftRepositoryProvider)
          .start(
            id: _shiftId,
            vehicleId: vehicle.id,
            startedAt: DateTime.now(),
            startKm: km,
          );
      if (!mounted) return;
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
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
              if (_error != null) ...[
                Text(
                  _error!,
                  style: const TextStyle(fontSize: 14, color: AppColors.error),
                ),
                const SizedBox(height: 12),
              ],
              PrimaryButton(
                label: _loading ? '시작하는 중…' : '근무 시작',
                onPressed: _selected == null || _loading ? null : _submit,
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
