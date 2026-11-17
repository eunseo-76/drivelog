import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:drivelog/core/widgets/primary_button.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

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
              PrimaryButton(
                label: '근무 시작',
                onPressed: _selected == null ? null : () {},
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
