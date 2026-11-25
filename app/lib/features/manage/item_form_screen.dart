import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:drivelog/core/widgets/labeled_switch.dart';
import 'package:drivelog/features/masters/master_form.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 품목 추가·수정(설계서 49). [itemTypeId]가 없으면 추가(맨 뒤).
class ItemFormScreen extends ConsumerStatefulWidget {
  const ItemFormScreen({super.key, this.itemTypeId});

  final String? itemTypeId;

  @override
  ConsumerState<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends ConsumerState<ItemFormScreen> {
  final _name = TextEditingController();
  final _unit = TextEditingController();
  bool _isProduct = false;
  bool _active = true;
  bool _saving = false;
  MasterSaveErrors _errors = const MasterSaveErrors();

  @override
  void initState() {
    super.initState();
    final items = ref.read(allItemTypesProvider).value ?? const [];
    final item = items.where((i) => i.id == widget.itemTypeId).firstOrNull;
    if (item == null) return;
    _name.text = item.name;
    _unit.text = item.unit;
    _isProduct = item.isProduct;
    _active = item.active;
  }

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    super.dispose();
  }

  bool get _ready =>
      _name.text.trim().isNotEmpty && _unit.text.trim().isNotEmpty;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _errors = const MasterSaveErrors();
    });
    try {
      await ref.read(mastersRepositoryProvider).saveItemType(
        widget.itemTypeId,
        {
          'name': _name.text.trim(),
          'unit': _unit.text.trim(),
          'is_product': _isProduct,
          if (widget.itemTypeId != null) 'active': _active,
        },
      );
      ref.invalidate(allItemTypesProvider);
      if (mounted) context.pop();
    } on ApiError catch (e) {
      if (mounted) setState(() => _errors = MasterSaveErrors.from(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.itemTypeId != null;
    return MasterFormScaffold(
      title: editing ? '품목 수정' : '품목 추가',
      canSave: _ready,
      saving: _saving,
      onSave: _save,
      error: _errors.general,
      fields: [
        LabeledField(
          label: '이름',
          controller: _name,
          errorText: _errors.fields['name'],
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 18),
        LabeledField(
          label: '단위',
          controller: _unit,
          trailingText: '수량 뒤에 붙는 말 · 예: 개, 대, 종',
          errorText: _errors.fields['unit'],
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 18),
        const Divider(height: 1),
        LabeledSwitch(
          label: '제품',
          description: '켜면 LOT 수가 필수이고, 공정·대차를 입력합니다.',
          value: _isProduct,
          onChanged: (value) => setState(() => _isProduct = value),
          errorText: _errors.fields['is_product'],
        ),
        if (editing)
          LabeledSwitch(
            label: '사용 중',
            description: '끄면 새로 고르는 목록에서 빠집니다. 남긴 기록은 그대로입니다.',
            value: _active,
            onChanged: (value) => setState(() => _active = value),
            errorText: _errors.fields['active'],
          ),
      ],
    );
  }
}
