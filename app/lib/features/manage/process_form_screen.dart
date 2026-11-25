import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:drivelog/core/widgets/labeled_switch.dart';
import 'package:drivelog/features/masters/master_form.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 공정 추가·수정(설계서 51). [processId]가 없으면 추가(맨 뒤).
class ProcessFormScreen extends ConsumerStatefulWidget {
  const ProcessFormScreen({super.key, this.processId});

  final String? processId;

  @override
  ConsumerState<ProcessFormScreen> createState() => _ProcessFormScreenState();
}

class _ProcessFormScreenState extends ConsumerState<ProcessFormScreen> {
  final _name = TextEditingController();
  bool _active = true;
  bool _saving = false;
  MasterSaveErrors _errors = const MasterSaveErrors();

  @override
  void initState() {
    super.initState();
    final processes = ref.read(allProcessesProvider).value ?? const [];
    final process = processes
        .where((p) => p.id == widget.processId)
        .firstOrNull;
    if (process == null) return;
    _name.text = process.name;
    _active = process.active;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _errors = const MasterSaveErrors();
    });
    try {
      await ref.read(mastersRepositoryProvider).saveProcess(widget.processId, {
        'name': _name.text.trim(),
        if (widget.processId != null) 'active': _active,
      });
      ref.invalidate(allProcessesProvider);
      if (mounted) context.pop();
    } on ApiError catch (e) {
      if (mounted) setState(() => _errors = MasterSaveErrors.from(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.processId != null;
    return MasterFormScaffold(
      title: editing ? '공정 수정' : '공정 추가',
      canSave: _name.text.trim().isNotEmpty,
      saving: _saving,
      onSave: _save,
      error: _errors.general,
      fields: [
        LabeledField(
          label: '이름',
          controller: _name,
          trailingText: '예: 베이킹',
          errorText: _errors.fields['name'],
          onChanged: (_) => setState(() {}),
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
