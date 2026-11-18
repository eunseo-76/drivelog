import 'package:dio/dio.dart';
import 'package:drivelog/core/api/api_client.dart';
import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/features/shift/shift_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 근무 관련 서버 요청.
class ShiftRepository {
  ShiftRepository(this._dio);

  final Dio _dio;

  /// 근무를 시작한다. 같은 id로 다시 보내면 서버가 기존 근무를 돌려준다.
  Future<Shift> start({
    required String id,
    required String vehicleId,
    required DateTime startedAt,
    required int startKm,
  }) async {
    try {
      final response = await _dio.post(
        'shifts/',
        data: {
          'id': id,
          'vehicle': vehicleId,
          'started_at': startedAt.toUtc().toIso8601String(),
          'start_km': startKm,
        },
      );
      return Shift.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }
}

final shiftRepositoryProvider = Provider<ShiftRepository>((ref) {
  return ShiftRepository(ref.watch(dioProvider));
});
