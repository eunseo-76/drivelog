import 'package:dio/dio.dart';
import 'package:drivelog/core/api/api_client.dart';
import 'package:drivelog/core/api/api_error.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 기사 한 명(`GET users/?group=driver`).
class Driver {
  const Driver({required this.id, required this.name});

  final String id;
  final String name;

  factory Driver.fromJson(Map<String, dynamic> json) =>
      Driver(id: json['id'] as String, name: json['name'] as String);
}

class ManageRepository {
  ManageRepository(this._dio);

  final Dio _dio;

  /// 재직 중인 기사 목록, 이름순.
  Future<List<Driver>> fetchDrivers() async {
    try {
      final response = await _dio.get(
        'users/',
        queryParameters: {'group': 'driver'},
      );
      return [
        for (final item in response.data as List)
          Driver.fromJson(item as Map<String, dynamic>),
      ];
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }
}

final manageRepositoryProvider = Provider<ManageRepository>(
  (ref) => ManageRepository(ref.watch(dioProvider)),
);

/// 기사▼ 목록.
final driversProvider = FutureProvider.autoDispose<List<Driver>>(
  (ref) => ref.watch(manageRepositoryProvider).fetchDrivers(),
);
