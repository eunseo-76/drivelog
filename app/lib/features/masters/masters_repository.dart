import 'package:dio/dio.dart';
import 'package:drivelog/core/api/api_client.dart';
import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MastersRepository {
  MastersRepository(this._dio);

  final Dio _dio;

  /// 목록 API를 받아 모델로 바꾼다.
  Future<List<T>> _fetchList<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    try {
      final response = await _dio.get(path);
      return (response.data as List)
          .map((item) => fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 기준 정보 한 줄을 추가(id 없음, POST)하거나 고칠 칸만 수정(PATCH)한다.
  Future<T> _save<T>(
    String path,
    String? id,
    Map<String, dynamic> data,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    try {
      final response = id == null
          ? await _dio.post(path, data: data)
          : await _dio.patch('$path$id/', data: data);
      return fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 차량 추가·수정. [id]가 없으면 추가.
  Future<Vehicle> saveVehicle(String? id, Map<String, dynamic> data) =>
      _save('vehicles/', id, data, Vehicle.fromJson);

  /// 고객사 추가·수정. [id]가 없으면 추가.
  Future<Customer> saveCustomer(String? id, Map<String, dynamic> data) =>
      _save('customers/', id, data, Customer.fromJson);

  /// 품목 추가·수정. [id]가 없으면 추가(맨 뒤).
  Future<ItemType> saveItemType(String? id, Map<String, dynamic> data) =>
      _save('item-types/', id, data, ItemType.fromJson);

  /// 공정 추가·수정. [id]가 없으면 추가(맨 뒤).
  Future<Process> saveProcess(String? id, Map<String, dynamic> data) =>
      _save('processes/', id, data, Process.fromJson);

  /// 거래처 추가·수정. [id]가 없으면 추가. customer_links를 보내면 통째로 바뀐다.
  Future<Place> savePlace(String? id, Map<String, dynamic> data) =>
      _save('places/', id, data, Place.fromJson);

  /// 사용 중인 차량. 근무 시작에서 고른다.
  Future<List<Vehicle>> fetchVehicles() async {
    final vehicles = await fetchAllVehicles();
    return vehicles.where((vehicle) => vehicle.active).toList();
  }

  /// 사용 중지된 차량까지 전부. 지난 기록의 차량 이름을 보여 줄 때.
  Future<List<Vehicle>> fetchAllVehicles() =>
      _fetchList('vehicles/', Vehicle.fromJson);

  /// 사용 중인 거래처
  Future<List<Place>> fetchAllPlaces() => _fetchList('places/', Place.fromJson);

  /// 사용 중인 고객사
  /// 사용 중지된 고객사까지 전부. 지난 기록의 칩, 설정 목록에서.
  Future<List<Customer>> fetchAllCustomers() =>
      _fetchList('customers/', Customer.fromJson);

  /// 사용 중지된 것까지 품목 전부 (sort_order 순)
  Future<List<ItemType>> fetchAllItemTypes() =>
      _fetchList('item-types/', ItemType.fromJson);

  /// 사용 중지된 것까지 공정 전부 (sort_order 순)
  Future<List<Process>> fetchAllProcesses() =>
      _fetchList('processes/', Process.fromJson);

  /// 설정값 key → value
  Future<Map<String, String>> fetchSettings() async {
    try {
      final response = await _dio.get('settings/');
      final items = (response.data as List).cast<Map<String, dynamic>>();
      return {
        for (final item in items)
          item['key'] as String: item['value'] as String,
      };
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }
}

final mastersRepositoryProvider = Provider<MastersRepository>((ref) {
  return MastersRepository(ref.watch(dioProvider));
});

final vehiclesProvider = FutureProvider<List<Vehicle>>((ref) {
  return ref.watch(mastersRepositoryProvider).fetchVehicles();
});

/// 사용 중지된 차량까지 전부. 지난 기록용.
final allVehiclesProvider = FutureProvider<List<Vehicle>>((ref) {
  return ref.watch(mastersRepositoryProvider).fetchAllVehicles();
});

final settingsProvider = FutureProvider<Map<String, String>>((ref) {
  return ref.watch(mastersRepositoryProvider).fetchSettings();
});

/// 사용 중지된 것까지 거래처 전부. 지난 기록의 장소 이름은 이걸로 찾는다.
final allPlacesProvider = FutureProvider<List<Place>>((ref) {
  return ref.watch(mastersRepositoryProvider).fetchAllPlaces();
});

/// 사용 중인 거래처. 도착 장소로 고른다.
final placesProvider = FutureProvider<List<Place>>((ref) async {
  final places = await ref.watch(allPlacesProvider.future);
  return places.where((place) => place.active).toList();
});

/// 사용 중지된 고객사까지 전부. 지난 기록의 칩은 이걸로 찾는다(끈 고객사도 보이게).
final allCustomersProvider = FutureProvider<List<Customer>>((ref) {
  return ref.watch(mastersRepositoryProvider).fetchAllCustomers();
});

/// 사용 중인 고객사. 인수처럼 새로 고르는 곳에서.
final customersProvider = FutureProvider<List<Customer>>((ref) async {
  final customers = await ref.watch(allCustomersProvider.future);
  return customers.where((customer) => customer.active).toList();
});

/// 사용 중지된 것까지 품목 전부. 지난 기록의 이름은 이걸로 찾는다.
final allItemTypesProvider = FutureProvider<List<ItemType>>((ref) {
  return ref.watch(mastersRepositoryProvider).fetchAllItemTypes();
});

/// 사용 중인 품목. 인수에서 고른다.
final itemTypesProvider = FutureProvider<List<ItemType>>((ref) async {
  final itemTypes = await ref.watch(allItemTypesProvider.future);
  return itemTypes.where((itemType) => itemType.active).toList();
});

/// 사용 중지된 것까지 공정 전부. 지난 기록의 이름은 이걸로 찾는다.
final allProcessesProvider = FutureProvider<List<Process>>((ref) {
  return ref.watch(mastersRepositoryProvider).fetchAllProcesses();
});

/// 사용 중인 공정. 인수에서 고른다.
final processesProvider = FutureProvider<List<Process>>((ref) async {
  final processes = await ref.watch(allProcessesProvider.future);
  return processes.where((process) => process.active).toList();
});

/// 사용 중인 기지. 비어 있으면 관리자 설정 문제. 2곳 이상이면 근무 시작 때 고른다(ADR 0012).
final basesProvider = FutureProvider<List<Place>>((ref) async {
  final places = await ref.watch(placesProvider.future);
  return places.where((place) => place.isBase).toList();
});
