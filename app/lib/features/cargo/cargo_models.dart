/// 물건. 제품은 대차 하나가 물건 하나(ADR 0008).
class Cargo {
  const Cargo({
    required this.id,
    required this.customerId,
    required this.itemTypeId,
    required this.version,
    required this.loaded,
    this.requesterId,
    this.processId,
    this.lotCount,
    this.qty,
    this.carts,
    this.destinationId,
    this.remainingLot,
    this.remainingQty,
    this.pickedUpAt,
    this.pickedUpPlaceId,
    this.events = const [],
  });

  final String id;
  final String customerId;
  final String? requesterId;
  final String itemTypeId;
  final String? processId;
  final int? lotCount;
  final int? qty;
  final int? carts;
  final String? destinationId;
  final int version;
  final bool loaded;
  final int? remainingLot;
  final int? remainingQty;
  final DateTime? pickedUpAt;
  final String? pickedUpPlaceId;
  final List<CargoEvent> events;

  /// 남은 양. 제품은 LOT, 그 밖에는 수량. 셀 수 없으면 null.
  int? get remaining => lotCount != null ? remainingLot : remainingQty;

  factory Cargo.fromJson(Map<String, dynamic> json) {
    final pickedUpAt = json['picked_up_at'] as String?;
    return Cargo(
      id: json['id'] as String,
      customerId: json['customer'] as String,
      requesterId: json['requester'] as String?,
      itemTypeId: json['item_type'] as String,
      processId: json['process'] as String?,
      lotCount: json['lot_count'] as int?,
      qty: json['qty'] as int?,
      carts: json['carts'] as int?,
      destinationId: json['destination'] as String?,
      version: json['version'] as int,
      loaded: json['loaded'] as bool,
      remainingLot: json['remaining_lot'] as int?,
      remainingQty: json['remaining_qty'] as int?,
      pickedUpAt: pickedUpAt == null ? null : DateTime.parse(pickedUpAt),
      pickedUpPlaceId: json['picked_up_place'] as String?,
      events: [
        for (final item in json['events'] as List? ?? const [])
          CargoEvent.fromJson(item as Map<String, dynamic>),
      ],
    );
  }
}

/// 인수·인계 기록. kind는 pickup, dropoff, partial_dropoff.
class CargoEvent {
  const CargoEvent({
    required this.id,
    required this.kind,
    required this.stopId,
    required this.recordedAt,
    required this.version,
    this.lotCount,
    this.qty,
  });

  final String id;
  final String kind;
  final String stopId;
  final DateTime recordedAt;
  final int version;
  final int? lotCount;
  final int? qty;

  bool get isPickup => kind == 'pickup';

  factory CargoEvent.fromJson(Map<String, dynamic> json) {
    return CargoEvent(
      id: json['id'] as String,
      kind: json['kind'] as String,
      stopId: json['stop'] as String,
      recordedAt: DateTime.parse(json['recorded_at'] as String),
      version: json['version'] as int,
      lotCount: json['lot_count'] as int?,
      qty: json['qty'] as int?,
    );
  }
}
