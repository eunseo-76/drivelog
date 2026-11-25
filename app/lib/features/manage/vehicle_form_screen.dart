import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:drivelog/core/widgets/labeled_switch.dart';
import 'package:drivelog/features/masters/master_form.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 차량 추가·수정(설계서 47). [vehicleId]가 없으면 추가.
class VehicleFormScreen extends ConsumerStatefulWidget {
  const VehicleFormScreen({super.key, this.vehicleId});

  final String? vehicleId;

  @override
  ConsumerState<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends ConsumerState<VehicleFormScreen> {
  final _name = TextEditingController();
  final _model = TextEditingController();
  final _plate = TextEditingController();
  bool _active = true;
  bool _saving = false;
  MasterSaveErrors _errors = const MasterSaveErrors();

  Vehicle? get _vehicle {
    final vehicles = ref.read(allVehiclesProvider).value ?? const [];
    return vehicles.where((v) => v.id == widget.vehicleId).firstOrNull;
  }

  @override
  void initState() {
    super.initState();
    final vehicle = _vehicle;
    if (vehicle == null) return;
    _name.text = vehicle.name;
    _model.text = vehicle.modelName;
    _plate.text = vehicle.plateNo;
    _active = vehicle.active;
  }

  @override
  void dispose() {
    _name.dispose();
    _model.dispose();
    _plate.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _errors = const MasterSaveErrors();
    });
    try {
      await ref.read(mastersRepositoryProvider).saveVehicle(widget.vehicleId, {
        'name': _name.text.trim(),
        'model_name': _model.text.trim(),
        'plate_no': _plate.text.trim(),
        if (widget.vehicleId != null) 'active': _active,
      });
      ref.invalidate(allVehiclesProvider);
      ref.invalidate(vehiclesProvider);
      if (mounted) context.pop();
    } on ApiError catch (e) {
      if (mounted) setState(() => _errors = MasterSaveErrors.from(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.vehicleId != null;
    return MasterFormScaffold(
      title: editing ? '차량 수정' : '차량 추가',
      canSave: _name.text.trim().isNotEmpty,
      saving: _saving,
      onSave: _save,
      error: _errors.general,
      fields: [
        LabeledField(
          label: '이름',
          controller: _name,
          trailingText: '예: 4호',
          errorText: _errors.fields['name'],
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 18),
        LabeledField(
          label: '차종',
          controller: _model,
          trailingText: '예: 1톤 탑차',
          errorText: _errors.fields['model_name'],
        ),
        const SizedBox(height: 18),
        LabeledField(
          label: '차량 번호',
          controller: _plate,
          errorText: _errors.fields['plate_no'],
        ),
        if (editing) ...[
          const SizedBox(height: 18),
          const Divider(height: 1),
          LabeledSwitch(
            label: '사용 중',
            description: '끄면 새로 고르는 목록에서 빠집니다. 남긴 기록은 그대로입니다.',
            value: _active,
            onChanged: (value) => setState(() => _active = value),
            errorText: _errors.fields['active'],
          ),
        ],
      ],
    );
  }
}
