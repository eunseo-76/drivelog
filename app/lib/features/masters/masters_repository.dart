import 'package:dio/dio.dart';
import 'package:drivelog/core/api/api_client.dart';
import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MastersRepository {
  MastersRepository(this._dio);

  final Dio _dio;

  /// 사용 중인 차량만 돌려준다.
  Future<List<Vehicle>> fetchVehicles() async {
    try {
      final response = await _dio.get('vehicles/');
      return (response.data as List)
          .map((item) => Vehicle.fromJson(item as Map<String, dynamic>))
          .where((vehicle) => vehicle.active)
          .toList();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 설정값을 key → value 로 돌려준다.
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

  /// 사용 중인 거래처만 돌려준다.
  Future<List<Place>> fetchPlaces() async {
    try {
      final response = await _dio.get('places/');
      return (response.data as List)
          .map((item) => Place.fromJson(item as Map<String, dynamic>))
          .where((place) => place.active)
          .toList();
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

final settingsProvider = FutureProvider<Map<String, String>>((ref) {
  return ref.watch(mastersRepositoryProvider).fetchSettings();
});

final placesProvider = FutureProvider<List<Place>>((ref) {
  return ref.watch(mastersRepositoryProvider).fetchPlaces();
});

/// 기지. 거래처 중 is_base인 첫 곳. 없으면 null(관리자 설정 문제).
final basePlaceProvider = FutureProvider<Place?>((ref) async {
  final places = await ref.watch(placesProvider.future);
  return places.where((place) => place.isBase).firstOrNull;
});
