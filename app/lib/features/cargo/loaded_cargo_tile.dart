import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/widgets/cargo_tile.dart';
import 'package:drivelog/features/cargo/cargo_models.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 물건 카드. 고객사·품목·장소 이름을 찾아 [CargoTile]을 채운다.
class LoadedCargoTile extends ConsumerWidget {
  const LoadedCargoTile({
    super.key,
    required this.cargo,
    this.footer,
    this.highlighted = false,
  });

  final Cargo cargo;
  final Widget? footer;
  final bool highlighted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customers =
        ref.watch(allCustomersProvider).value ?? const <Customer>[];
    final places = ref.watch(allPlacesProvider).value ?? const <Place>[];
    final itemTypes =
        ref.watch(allItemTypesProvider).value ?? const <ItemType>[];
    final processes =
        ref.watch(allProcessesProvider).value ?? const <Process>[];

    String placeLabel(String? id) =>
        places.where((p) => p.id == id).firstOrNull?.label ?? '';

    final customer = customers
        .where((c) => c.id == cargo.customerId)
        .firstOrNull;
    final itemType = itemTypes
        .where((i) => i.id == cargo.itemTypeId)
        .firstOrNull;
    final process = processes.where((p) => p.id == cargo.processId).firstOrNull;
    final destination = cargo.destinationId == null
        ? '모름'
        : placeLabel(cargo.destinationId);
    return CargoTile(
      customerLabel: customer?.shortName ?? '',
      customerColor: customer?.color ?? '',
      title: cargoTitle(cargo, itemType, process),
      route:
          '(${placeLabel(cargo.requesterId)}) '
          '${placeLabel(cargo.pickedUpPlaceId)} → $destination',
      footer: footer,
      highlighted: highlighted,
    );
  }
}

/// 물건 제목. 예: BK 10 LOT · 1,200 PNL / BK 6/10 LOT / 제판 3종
String cargoTitle(
  Cargo cargo,
  ItemType? itemType,
  Process? process, {
  bool showRemaining = true,
}) {
  final unit = itemType?.unit ?? '';
  final lotCount = cargo.lotCount;
  final qty = cargo.qty;
  if (lotCount == null) {
    final name = itemType?.name ?? '';
    if (qty == null) return name;
    final remaining = cargo.remainingQty;
    return showRemaining && remaining != null && remaining != qty
        ? '$name $remaining/${formatNumber(qty)}$unit'
        : '$name ${formatNumber(qty)}$unit';
  }
  final remaining = cargo.remainingLot;
  final lot = showRemaining && remaining != null && remaining != lotCount
      ? '$remaining/$lotCount LOT'
      : '$lotCount LOT';
  final parts = ['${process?.name ?? itemType?.name ?? ''} $lot'];
  if (qty != null) parts.add('${formatNumber(qty)} $unit');
  return parts.join(' · ');
}

/// 4 LOT, 2종처럼 단위를 붙인다.
String amountText(int n, String unit) => unit == 'LOT' ? '$n LOT' : '$n$unit';

/// 기록 제목. 일부 인계는 내린 양, 그 밖에는 물건 전체.
String recordTitle(
  Cargo cargo,
  CargoEvent event,
  ItemType? itemType,
  Process? process,
) {
  final name = process?.name ?? itemType?.name ?? '';
  final unit = cargo.lotCount != null ? 'LOT' : itemType?.unit ?? '';
  if (event.kind == 'partial_dropoff') {
    final amount = event.lotCount ?? event.qty;
    if (amount != null) return '$name ${amountText(amount, unit)}';
  }
  final partials = cargo.events.where((e) => e.kind == 'partial_dropoff');
  final total = cargo.lotCount ?? cargo.qty;
  if (event.kind == 'dropoff' && partials.isNotEmpty && total != null) {
    final done = partials.fold(0, (sum, e) => sum + (e.lotCount ?? e.qty ?? 0));
    return '$name 나머지 ${amountText(total - done, unit)}';
  }
  return cargoTitle(cargo, itemType, process, showRemaining: false);
}
