import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/number_stepper.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:drivelog/features/shift/shift_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 인수 입력(설계서 08). 지금 정차에서 물건을 싣는다.
class PickupScreen extends ConsumerStatefulWidget {
  const PickupScreen({super.key});

  @override
  ConsumerState<PickupScreen> createState() => _PickupScreenState();
}

const _qtyPresets = [1200, 2400, 3600, 4800];

class _PickupScreenState extends ConsumerState<PickupScreen> {
  String? _customerId;
  String? _requesterId;
  String? _itemTypeId;
  String? _processId;
  int? _qty;
  List<int?> _lots = [];
  int _activeLot = 0;

  /// 품목이 바뀌면 제품 전용 칸과 수량(단위가 다름)을 비운다.
  void _selectItemType(String id) {
    if (id == _itemTypeId) return;
    setState(() {
      _itemTypeId = id;
      _processId = null;
      _qty = null;
      _lots = [];
      _activeLot = 0;
    });
  }

  /// 대차 수만큼 LOT 줄을 맞춘다. 넣은 값은 앞에서부터 유지.
  void _setCarts(int count) {
    setState(() {
      _lots = List.generate(count, (i) => i < _lots.length ? _lots[i] : null);
      final empty = _lots.indexWhere((lot) => lot == null);
      _activeLot = empty >= 0 ? empty : count - 1;
      if (count > 1) _qty = null;
    });
  }

  /// 칩으로 고른 줄에 넣고, 다음 빈 줄로 넘어간다.
  void _fillActiveLot(int value) {
    setState(() {
      _lots[_activeLot] = value;
      final empty = _lots.indexWhere((lot) => lot == null);
      if (empty >= 0) _activeLot = empty;
    });
  }

  Future<void> _enterQty(String unit) async {
    final value = await showDialog<int>(
      context: context,
      builder: (context) => _QtyDialog(unit: unit, initial: _qty),
    );
    if (value != null && mounted) setState(() => _qty = value);
  }

  List<Widget> _productFields(ItemType itemType, List<Process> processes) {
    final customQty = _qty != null && !_qtyPresets.contains(_qty);
    return [
      _ChoiceGroup(
        title: '공정',
        hint: '선택',
        choices: [for (final p in processes) _Choice(p.id, p.name)],
        selectedId: _processId,
        onSelect: (id) =>
            setState(() => _processId = _processId == id ? null : id),
      ),
      const SizedBox(height: 28),
      _ChoiceGroup(
        title: '대차',
        columns: 4,
        choices: [for (var n = 1; n <= 4; n++) _Choice('$n', '$n대차')],
        selectedId: _lots.isEmpty ? null : '${_lots.length}',
        onSelect: (id) => _setCarts(int.parse(id)),
      ),
      if (_lots.isNotEmpty) ...[
        const SizedBox(height: 28),
        const _SectionTitle(title: '대차별 LOT'),
        const SizedBox(height: 10),
        for (var i = 0; i < _lots.length; i++)
          _LotRow(
            label: '${i + 1}대차',
            value: _lots[i],
            active: i == _activeLot,
            onTap: () => setState(() => _activeLot = i),
            onChanged: (value) => setState(() {
              _lots[i] = value;
              _activeLot = i;
            }),
          ),
        const SizedBox(height: 10),
        _ChoiceGroup(
          columns: 5,
          choices: [for (var n = 1; n <= 10; n++) _Choice('$n', '$n')],
          selectedId: _lots[_activeLot]?.toString(),
          onSelect: (id) => _fillActiveLot(int.parse(id)),
        ),
      ],
      if (_lots.length == 1) ...[
        const SizedBox(height: 28),
        _ChoiceGroup(
          title: '수량',
          hint: '${itemType.unit} · 선택',
          choices: [
            for (final n in _qtyPresets) _Choice('$n', formatNumber(n)),
            _Choice('custom', customQty ? formatNumber(_qty!) : '직접 입력'),
          ],
          selectedId: customQty ? 'custom' : _qty?.toString(),
          onSelect: (id) {
            if (id == 'custom') {
              _enterQty(itemType.unit);
              return;
            }
            final n = int.parse(id);
            setState(() => _qty = _qty == n ? null : n);
          },
        ),
      ],
    ];
  }

  List<Widget> _otherFields(ItemType itemType) {
    return [
      _SectionTitle(title: '수량', hint: '${itemType.unit} · 선택'),
      const SizedBox(height: 10),
      NumberStepper(
        value: _qty,
        max: 99,
        allowEmpty: true,
        onChanged: (value) => setState(() => _qty = value),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(shiftProgressProvider).value;
    final stop = progress?.lastStop;
    if (progress == null || stop == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final places = ref.watch(placesProvider).value ?? const <Place>[];
    final customers = ref.watch(customersProvider).value ?? const <Customer>[];
    final itemTypes = ref.watch(itemTypesProvider).value ?? const <ItemType>[];
    final processes = ref.watch(processesProvider).value ?? const <Process>[];
    final itemType = itemTypes.where((i) => i.id == _itemTypeId).firstOrNull;
    final place = places.where((p) => p.id == stop.placeId).firstOrNull;
    final run = progress.hasOpenRun ? ' · ${progress.runs.length}회차' : '';

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PickupHeader(
              title: '인수 · ${place?.label ?? ''}',
              subtitle: '${formatTime(stop.arrivedAt)} 도착$run',
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ChoiceGroup(
                      title: '고객사',
                      choices: [
                        for (final c in customers) _Choice(c.id, c.name),
                      ],
                      selectedId: _customerId,
                      onSelect: (id) => setState(() => _customerId = id),
                    ),
                    const SizedBox(height: 28),
                    _ChoiceGroup(
                      title: '의뢰처',
                      choices: [for (final p in places) _Choice(p.id, p.label)],
                      selectedId: _requesterId,
                      onSelect: (id) => setState(() => _requesterId = id),
                      collapsedCount: 5,
                    ),
                    const SizedBox(height: 28),
                    _ChoiceGroup(
                      title: '품목',
                      choices: [
                        for (final i in itemTypes) _Choice(i.id, i.name),
                      ],
                      selectedId: _itemTypeId,
                      onSelect: _selectItemType,
                    ),
                    if (itemType != null) ...[
                      const SizedBox(height: 28),
                      if (itemType.isProduct)
                        ..._productFields(itemType, processes)
                      else
                        ..._otherFields(itemType),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickupHeader extends StatelessWidget {
  const _PickupHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 16, 8),
        child: Row(
          children: [
            IconButton(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.chevron_left, size: 28),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Choice {
  const _Choice(this.id, this.label);

  final String id;
  final String label;
}

/// 제목 + 칩 격자. [collapsedCount]보다 많으면 접어 두고 '더보기'.
class _ChoiceGroup extends StatefulWidget {
  const _ChoiceGroup({
    required this.choices,
    required this.selectedId,
    required this.onSelect,
    this.title,
    this.hint,
    this.columns = 3,
    this.collapsedCount,
  });

  final String? title;
  final List<_Choice> choices;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final String? hint;
  final int columns;
  final int? collapsedCount;

  @override
  State<_ChoiceGroup> createState() => _ChoiceGroupState();
}

class _ChoiceGroupState extends State<_ChoiceGroup> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final limit = widget.collapsedCount;
    final choices = widget.choices;
    final selectedHidden =
        limit != null &&
        choices.skip(limit).any((c) => c.id == widget.selectedId);
    final collapsed =
        !_expanded &&
        !selectedHidden &&
        limit != null &&
        choices.length > limit;
    final visible = collapsed ? choices.take(limit).toList() : choices;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.title case final title?) ...[
          _SectionTitle(title: title, hint: widget.hint),
          const SizedBox(height: 10),
        ],
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: widget.columns,
            mainAxisExtent: 48,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
          ),
          itemCount: visible.length + (collapsed ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == visible.length) {
              return _ChipButton(
                label: '더보기',
                selected: false,
                onTap: () => setState(() => _expanded = true),
              );
            }
            final choice = visible[index];
            return _ChipButton(
              label: choice.label,
              selected: choice.id == widget.selectedId,
              onTap: () => widget.onSelect(choice.id),
            );
          },
        ),
      ],
    );
  }
}

class _ChipButton extends StatelessWidget {
  const _ChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : AppColors.fill,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Center(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              color: selected ? AppColors.textOnPrimary : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.hint});

  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final hint = this.hint;
    return Text.rich(
      TextSpan(
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        children: [
          TextSpan(text: title),
          if (hint != null)
            TextSpan(
              text: '  $hint',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: AppColors.textMuted,
              ),
            ),
        ],
      ),
    );
  }
}

/// 수량 직접 입력 창. 확인하면 숫자를 돌려준다.
class _QtyDialog extends StatefulWidget {
  const _QtyDialog({required this.unit, required this.initial});

  final String unit;
  final int? initial;

  @override
  State<_QtyDialog> createState() => _QtyDialogState();
}

class _QtyDialogState extends State<_QtyDialog> {
  late final _controller = TextEditingController(
    text: widget.initial?.toString() ?? '',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    final value = int.tryParse(_controller.text);
    Navigator.pop(context, value != null && value > 0 ? value : null);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('수량 (${widget.unit})'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onSubmitted: (_) => _confirm(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        TextButton(onPressed: _confirm, child: const Text('확인')),
      ],
    );
  }
}

/// 대차별 LOT 한 줄. 고른 줄은 칩 입력이 들어가는 곳.
class _LotRow extends StatelessWidget {
  const _LotRow({
    required this.label,
    required this.value,
    required this.active,
    required this.onTap,
    required this.onChanged,
  });

  final String label;
  final int? value;
  final bool active;
  final VoidCallback onTap;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? AppColors.fill : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ),
              NumberStepper(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}
