import 'package:drivelog/features/masters/master_list_view.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/master_row.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 설정 · 차량 목록(설계서 40)
class VehicleSettingsScreen extends ConsumerWidget {
  const VehicleSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicles = ref.watch(allVehiclesProvider);
    final count = vehicles.value?.length;
    return MasterListScaffold(
      title: '차량',
      count: count == null ? null : '$count대',
      onAdd: () => context.push('/manage/vehicles/new'),
      body: SingleChildScrollView(
        child: MasterRows<Vehicle>(
          value: vehicles,
          onRetry: () => ref.invalidate(allVehiclesProvider),
          isActive: (vehicle) => vehicle.active,
          rowBuilder: (vehicle) => MasterRow(
            name: vehicle.name,
            active: vehicle.active,
            subtitle: _describe(vehicle),
            onTap: () => context.push('/manage/vehicles/${vehicle.id}'),
          ),
        ),
      ),
    );
  }

  /// 차종 · 번호판. 비어 있는 칸은 뺀다.
  String _describe(Vehicle vehicle) => [
    vehicle.modelName,
    vehicle.plateNo,
  ].where((text) => text.isNotEmpty).join(' · ');
}
