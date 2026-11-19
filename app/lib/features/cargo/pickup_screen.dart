import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/customer_chip.dart';
import 'package:drivelog/core/widgets/number_stepper.dart';
import 'package:drivelog/core/widgets/submit_button.dart';
import 'package:drivelog/features/cargo/cargo_repository.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:drivelog/features/shift/shift_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

/// 인수 입력(설계서 08). 지금 정차에서 물건을 싣는다.
class PickupScreen extends ConsumerStatefulWidget {
  const PickupScreen({super.key});

  @override
  ConsumerState<PickupScreen> createState() => _PickupScreenState();
}

const _qtyPresets = [1200, 2400, 3600, 4800];
const _unknown = 'unknown';

class _PickupScreenState extends ConsumerState<PickupScreen> {
  String? _customerId;
  String? _requesterId;
  String? _itemTypeId;
  String? _processId;
  int? _qty;
  List<int?> _lots = [];
  List<int?> _pnls = [];
  int _activeLot = 0;
  String? _destination;

  final _ids = List.generate(
    4,
    (_) => (cargo: const Uuid().v4(), event: const Uuid().v4()),
  );
  DateTime? _recordedAt;
  bool _saving = false;
  String? _error;

  bool _isReady(ItemType? itemType) {
    if (_customerId == null || _requesterId == null) return false;
    if (itemType == null || _destination == null) return false;
    if (!itemType.isProduct) return true;
    return _lots.isNotEmpty && _lots.every((lot) => lot != null);
  }

  /// 대차 수만큼 물건을 저장한다(ADR 0008). 다시 눌러도 같은 id·시각.
  Future<void> _submit(String stopId, ItemType itemType) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final recordedAt = _recordedAt ??= DateTime.now();
    final lots = itemType.isProduct ? _lots : <int?>[null];
    final repository = ref.read(cargoRepositoryProvider);
    try {
      for (var i = 0; i < lots.length; i++) {
        await repository.pickUp(
          id: _ids[i].cargo,
          eventId: _ids[i].event,
          stopId: stopId,
          recordedAt: recordedAt,
          customerId: _customerId!,
          requesterId: _requesterId!,
          itemTypeId: itemType.id,
          processId: _processId,
          lotCount: lots[i],
          qty: itemType.isProduct ? _pnls[i] : _qty,
          carts: itemType.isProduct ? 1 : null,
          destinationId: _destination == _unknown ? null : _destination,
          usedSuggestion: false,
        );
      }
      if (!mounted) return;
      ref.invalidate(loadedCargosProvider);
      context.pop();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = _messageFor(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _messageFor(ApiError error) {
    if (error.kind == ApiErrorKind.network) {
      return '서버에 연결할 수 없습니다. 다시 눌러 주세요.';
    }
    if (error.hasCode('outside_stop_time')) {
      return '폰 시계가 맞지 않습니다. 설정에서 자동 시간을 켜 주세요.';
    }
    if (error.hasCode('shift_already_ended')) {
      return '이미 끝난 근무입니다.';
    }
    return '잠시 후 다시 시도해 주세요.';
  }

  /// 품목이 바뀌면 제품 전용 칸과 수량(단위가 다름)을 비운다.
  void _selectItemType(String id) {
    if (id == _itemTypeId) return;
    setState(() {
      _itemTypeId = id;
      _processId = null;
      _qty = null;
      _lots = [];
      _pnls = [];
      _activeLot = 0;
    });
  }

  /// 대차 수만큼 LOT 줄을 맞춘다. 넣은 값은 앞에서부터 유지.
  void _setCarts(int count) {
    setState(() {
      _lots = List.generate(count, (i) => i < _lots.length ? _lots[i] : null);
      _pnls = List.generate(count, (i) => i < _pnls.length ? _pnls[i] : null);
      final empty = _lots.indexWhere((lot) => lot == null);
      _activeLot = empty >= 0 ? empty : count - 1;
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

  /// 그 대차의 PNL을 고른다. 아래 선택 창 → (직접 입력이면) 숫자 창.
  Future<void> _pickPnl(int index, String unit) async {
    final choice = await showModalBottomSheet<({int? value, bool custom})>(
      context: context,
      builder: (context) => _PnlSheet(title: '${index + 1}대차 수량 ($unit)'),
    );
    if (choice == null || !mounted) return;
    var value = choice.value;
    if (choice.custom) {
      value = await showDialog<int>(
        context: context,
        builder: (context) => _QtyDialog(unit: unit, initial: _pnls[index]),
      );
      if (value == null || !mounted) return;
    }
    setState(() {
      _pnls[index] = value;
      _activeLot = index;
    });
  }

  List<Widget> _productFields(ItemType itemType, List<Process> processes) {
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
            pnl: _pnls[i],
            onPnlTap: () => _pickPnl(i, itemType.unit),
          ),
        const SizedBox(height: 10),
        _ChoiceGroup(
          columns: 5,
          choices: [for (var n = 1; n <= 10; n++) _Choice('$n', '$n')],
          selectedId: _lots[_activeLot]?.toString(),
          onSelect: (id) => _fillActiveLot(int.parse(id)),
        ),
      ],
    ];
  }

  /// 요약 카드 첫 줄. 예: BK 3대차 · 22 LOT / 제판 3종
  String _describe(ItemType itemType, List<Process> processes) {
    if (!itemType.isProduct) {
      final qty = _qty;
      return qty == null
          ? itemType.name
          : '${itemType.name} ${formatNumber(qty)}${itemType.unit}';
    }
    final process = processes.where((p) => p.id == _processId).firstOrNull;
    final parts = [process?.name ?? itemType.name];
    if (_lots.isNotEmpty) {
      final total = _lots.fold<int>(0, (sum, lot) => sum + (lot ?? 0));
      parts.add('${_lots.length}대차 · $total LOT');
    }
    final pnls = _pnls.whereType<int>();
    if (pnls.isNotEmpty) {
      final total = pnls.fold<int>(0, (sum, pnl) => sum + pnl);
      parts.add('${formatNumber(total)} ${itemType.unit}');
    }
    return parts.join(' · ');
  }

  String _destinationLabel(List<Place> places) {
    if (_destination == null) return '—';
    if (_destination == _unknown) return '모름';
    return places.where((p) => p.id == _destination).firstOrNull?.label ?? '';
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
    final customer = customers.where((c) => c.id == _customerId).firstOrNull;
    final requester = places.where((p) => p.id == _requesterId).firstOrNull;
    final destinations = places.where((p) => p.id != stop.placeId).toList();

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
                    const SizedBox(height: 28),
                    _ChoiceGroup(
                      title: '목적지',
                      choices: [
                        for (final p in destinations.take(4))
                          _Choice(p.id, p.label),
                        const _Choice(_unknown, '모름'),
                        for (final p in destinations.skip(4))
                          _Choice(p.id, p.label),
                      ],
                      selectedId: _destination,
                      onSelect: (id) => setState(() => _destination = id),
                      collapsedCount: 5,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (customer != null && itemType != null) ...[
                    _Summary(
                      customer: customer,
                      description: _describe(itemType, processes),
                      route:
                          '(${requester?.label ?? '—'}) ${place?.label ?? ''}'
                          ' → ${_destinationLabel(places)}',
                    ),
                    const SizedBox(height: 10),
                  ],
                  SubmitButton(
                    label: _saving ? '저장 중…' : '인수 완료',
                    onPressed: _saving || !_isReady(itemType)
                        ? null
                        : () => _submit(stop.id, itemType!),
                    error: _error,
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
    required this.pnl,
    required this.onPnlTap,
  });

  final String label;
  final int? value;
  final bool active;
  final VoidCallback onTap;
  final ValueChanged<int?> onChanged;
  final int? pnl;
  final VoidCallback onPnlTap;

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
              const SizedBox(width: 8),
              SizedBox(
                width: 72,
                height: 40,
                child: OutlinedButton(
                  onPressed: onPnlTap,
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    foregroundColor: pnl == null
                        ? AppColors.textMuted
                        : AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: const TextStyle(fontSize: 13),
                  ),
                  child: Text(pnl == null ? 'PNL' : formatNumber(pnl!)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 아래 요약 카드: 고객사 칩 + 물건, (의뢰처) 여기 → 목적지
class _Summary extends StatelessWidget {
  const _Summary({
    required this.customer,
    required this.description,
    required this.route,
  });

  final Customer customer;
  final String description;
  final String route;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CustomerChip(label: customer.shortName, color: customer.color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    description,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              route,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 대차 하나의 PNL 고르기. (값, 직접 입력 여부)를 돌려준다. 지우기는 값 null.
class _PnlSheet extends StatelessWidget {
  const _PnlSheet({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    void pick(int? value, {bool custom = false}) =>
        Navigator.pop(context, (value: value, custom: custom));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionTitle(title: title),
            const SizedBox(height: 12),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 3,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 2.4,
              children: [
                for (final n in _qtyPresets)
                  _ChipButton(
                    label: formatNumber(n),
                    selected: false,
                    onTap: () => pick(n),
                  ),
                _ChipButton(
                  label: '직접 입력',
                  selected: false,
                  onTap: () => pick(null, custom: true),
                ),
                _ChipButton(
                  label: '지우기',
                  selected: false,
                  onTap: () => pick(null),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
