import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:drivelog/core/widgets/labeled_switch.dart';
import 'package:drivelog/features/manage/customer_link_picker.dart';
import 'package:drivelog/features/masters/master_form.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 거래처 추가·수정(설계서 50). [placeId]가 없으면 추가. 좌표·반경은 /admin에서.
class PlaceFormScreen extends ConsumerStatefulWidget {
  const PlaceFormScreen({super.key, this.placeId});

  final String? placeId;

  @override
  ConsumerState<PlaceFormScreen> createState() => _PlaceFormScreenState();
}

class _PlaceFormScreenState extends ConsumerState<PlaceFormScreen> {
  final _name = TextEditingController();
  final _shortName = TextEditingController();
  final _address = TextEditingController();
  final _building = TextEditingController();
  List<CustomerLink> _links = [];
  bool _isBase = false;
  bool _active = true;
  bool _saving = false;
  MasterSaveErrors _errors = const MasterSaveErrors();

  @override
  void initState() {
    super.initState();
    final places = ref.read(allPlacesProvider).value ?? const [];
    final place = places.where((p) => p.id == widget.placeId).firstOrNull;
    if (place == null) return;
    _name.text = place.name;
    _shortName.text = place.shortName;
    _address.text = place.address;
    _building.text = place.building;
    _links = place.customerLinks;
    _isBase = place.isBase;
    _active = place.active;
  }

  @override
  void dispose() {
    _name.dispose();
    _shortName.dispose();
    _address.dispose();
    _building.dispose();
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
      await ref.read(mastersRepositoryProvider).savePlace(widget.placeId, {
        'name': _name.text.trim(),
        'short_name': _shortName.text.trim(),
        'address': _address.text.trim(),
        'building': _building.text.trim(),
        'is_base': _isBase,
        'customer_links': [
          for (final link in _links)
            {'customer': link.customerId, 'is_default': link.isDefault},
        ],
        if (widget.placeId != null) 'active': _active,
      });
      ref.invalidate(allPlacesProvider);
      if (mounted) context.pop();
    } on ApiError catch (e) {
      if (mounted) setState(() => _errors = MasterSaveErrors.from(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// 고를 수 있는 고객사: 사용 중인 것 + 이미 연결된 사용 중지 고객사(모르게 빠지지 않도록).
  List<Customer> _pickable(List<Customer> all) {
    final linked = _links.map((link) => link.customerId).toSet();
    return all.where((c) => c.active || linked.contains(c.id)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.placeId != null;
    final customers = ref.watch(allCustomersProvider).value ?? const [];
    void refresh(String _) => setState(() {});
    return MasterFormScaffold(
      title: editing ? '거래처 수정' : '거래처 추가',
      canSave: _ready,
      saving: _saving,
      onSave: _save,
      error: _errors.general,
      fields: [
        LabeledField(
          label: '이름',
          controller: _name,
          errorText: _errors.fields['name'],
          onChanged: refresh,
        ),
        const SizedBox(height: 18),
        LabeledField(
          label: '약칭',
          controller: _shortName,
          trailingText: '20자까지',
          inputFormatters: [LengthLimitingTextInputFormatter(20)],
          errorText: _errors.fields['short_name'],
          onChanged: refresh,
        ),
        const SizedBox(height: 18),
        LabeledField(
          label: '주소',
          controller: _address,
          errorText: _errors.fields['address'],
        ),
        const SizedBox(height: 18),
        LabeledField(
          label: '같은 건물',
          controller: _building,
          trailingText: '같은 건물끼리 같은 이름 · 예: 테라',
          errorText: _errors.fields['building'],
        ),
        const SizedBox(height: 18),
        CustomerLinkPicker(
          customers: _pickable(customers),
          links: _links,
          onChanged: (links) => setState(() => _links = links),
          errorText: _errors.fields['customer_links'],
        ),
        const SizedBox(height: 18),
        const Divider(height: 1),
        LabeledSwitch(
          label: '기지',
          description: '출발·도착하면 회차가 시작·끝납니다. 정차 기록이 있으면 바꿀 수 없습니다.',
          value: _isBase,
          onChanged: (value) => setState(() => _isBase = value),
          errorText: _errors.fields['is_base'],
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
