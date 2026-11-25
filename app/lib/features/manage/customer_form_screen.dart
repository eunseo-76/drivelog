import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/color_swatch_picker.dart';
import 'package:drivelog/core/widgets/customer_chip.dart';
import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:drivelog/core/widgets/labeled_switch.dart';
import 'package:drivelog/features/masters/master_form.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 고객사 추가·수정(설계서 48). [customerId]가 없으면 추가.
class CustomerFormScreen extends ConsumerStatefulWidget {
  const CustomerFormScreen({super.key, this.customerId});

  final String? customerId;

  @override
  ConsumerState<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends ConsumerState<CustomerFormScreen> {
  final _name = TextEditingController();
  final _shortName = TextEditingController();
  String _color = 'gray';
  bool _active = true;
  bool _saving = false;
  MasterSaveErrors _errors = const MasterSaveErrors();

  @override
  void initState() {
    super.initState();
    final customers = ref.read(allCustomersProvider).value ?? const [];
    final customer = customers
        .where((c) => c.id == widget.customerId)
        .firstOrNull;
    if (customer == null) return;
    _name.text = customer.name;
    _shortName.text = customer.shortName;
    _color = customer.color;
    _active = customer.active;
  }

  @override
  void dispose() {
    _name.dispose();
    _shortName.dispose();
    super.dispose();
  }

  bool get _ready =>
      _name.text.trim().isNotEmpty && _shortName.text.trim().isNotEmpty;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _errors = const MasterSaveErrors();
    });
    try {
      await ref.read(mastersRepositoryProvider).saveCustomer(
        widget.customerId,
        {
          'name': _name.text.trim(),
          'short_name': _shortName.text.trim(),
          'color': _color,
          if (widget.customerId != null) 'active': _active,
        },
      );
      ref.invalidate(allCustomersProvider);
      if (mounted) context.pop();
    } on ApiError catch (e) {
      if (mounted) setState(() => _errors = MasterSaveErrors.from(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.customerId != null;
    final shortName = _shortName.text.trim();
    return MasterFormScaffold(
      title: editing ? '고객사 수정' : '고객사 추가',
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
          label: '약칭',
          controller: _shortName,
          trailingText: '칩에 보이는 짧은 이름 · 10자까지',
          inputFormatters: [LengthLimitingTextInputFormatter(10)],
          errorText: _errors.fields['short_name'],
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 18),
        const Text(
          '칩 색',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        ColorSwatchPicker(
          selected: _color,
          onSelected: (color) => setState(() => _color = color),
        ),
        const SizedBox(height: 14),
        Row(
          spacing: 8,
          children: [
            const Text(
              '미리보기',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            CustomerChip(
              label: shortName.isEmpty ? '약칭' : shortName,
              color: _color,
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          '연결 거래처는 거래처 화면에서 고릅니다.',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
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
