/// 차량. 근무 시작 때 고른다.
class Vehicle {
  const Vehicle({
    required this.id,
    required this.modelName,
    required this.name,
    required this.active,
    required this.inUse,
    this.plateNo = '',
    this.lastEndKm,
  });

  final String id;
  final String modelName;
  final String name;
  final bool active;

  /// 차량 번호. 예: 경기 80바 1234
  final String plateNo;

  final bool inUse;

  final int? lastEndKm;

  factory Vehicle.fromJson(Map<String, dynamic> json) {
    return Vehicle(
      id: json['id'] as String,
      modelName: json['model_name'] as String,
      name: json['name'] as String,
      active: json['active'] as bool,
      inUse: json['in_use'] as bool,
      plateNo: json['plate_no'] as String? ?? '',
      lastEndKm: json['last_end_km'] as int?,
    );
  }
}

/// 거래처. 도착 장소로 고른다. 기지도 거래처 중 하나.
class Place {
  const Place({
    required this.id,
    required this.name,
    required this.shortName,
    required this.isBase,
    required this.active,
    required this.customerLinks,
    this.address = '',
    this.building = '',
  });

  final String id;
  final String name;
  final String shortName;
  final bool isBase;
  final bool active;
  final List<CustomerLink> customerLinks;
  final String address;

  /// 같은 건물 묶음 이름. 같은 건물의 거래처끼리 같은 값.
  final String building;

  String get label => shortName.isEmpty ? name : shortName;

  factory Place.fromJson(Map<String, dynamic> json) {
    return Place(
      id: json['id'] as String,
      name: json['name'] as String,
      shortName: json['short_name'] as String,
      isBase: json['is_base'] as bool,
      active: json['active'] as bool,
      address: json['address'] as String? ?? '',
      building: json['building'] as String? ?? '',
      customerLinks: (json['customer_links'] as List)
          .map((item) => CustomerLink.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

class CustomerLink {
  const CustomerLink({required this.customerId, required this.isDefault});

  final String customerId;
  final bool isDefault;

  factory CustomerLink.fromJson(Map<String, dynamic> json) {
    return CustomerLink(
      customerId: json['customer'] as String,
      isDefault: json['is_default'] as bool,
    );
  }
}

class Customer {
  const Customer({
    required this.id,
    required this.name,
    required this.shortName,
    required this.color,
    required this.active,
  });

  final String id;
  final String name;
  final String shortName;
  final String color;
  final bool active;

  factory Customer.fromJson(Map<String, dynamic> json) {
    return Customer(
      id: json['id'] as String,
      name: json['name'] as String,
      shortName: json['short_name'] as String,
      color: json['color'] as String,
      active: json['active'] as bool,
    );
  }
}

/// 제품이면 LOT 수가 필수이고 공정·대차를 고른다.
class ItemType {
  const ItemType({
    required this.id,
    required this.name,
    required this.unit,
    required this.isProduct,
    required this.active,
  });

  final String id;
  final String name;
  final String unit;
  final bool isProduct;
  final bool active;

  factory ItemType.fromJson(Map<String, dynamic> json) {
    return ItemType(
      id: json['id'] as String,
      name: json['name'] as String,
      unit: json['unit'] as String,
      isProduct: json['is_product'] as bool,
      active: json['active'] as bool,
    );
  }
}

class Process {
  const Process({required this.id, required this.name, required this.active});

  final String id;
  final String name;
  final bool active;

  factory Process.fromJson(Map<String, dynamic> json) {
    return Process(
      id: json['id'] as String,
      name: json['name'] as String,
      active: json['active'] as bool,
    );
  }
}
