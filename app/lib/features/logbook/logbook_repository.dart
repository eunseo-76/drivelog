import 'package:dio/dio.dart';
import 'package:drivelog/core/api/api_client.dart';
import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/features/logbook/logbook_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LogbookRepository {
  LogbookRepository(this._dio);

  final Dio _dio;

  /// 근무 하나의 회차·정차·물건을 한 번에 받는다.
  Future<ShiftLogbook> fetch(String shiftId) async {
    try {
      final response = await _dio.get('shifts/$shiftId/logbook/');
      return ShiftLogbook.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }
}

final logbookRepositoryProvider = Provider<LogbookRepository>((ref) {
  return LogbookRepository(ref.watch(dioProvider));
});

/// 근무 id별 운행 기록. 화면을 떠나면 버려서, 다시 들어오면 새로 받는다.
final shiftLogbookProvider = FutureProvider.autoDispose
    .family<ShiftLogbook, String>((ref, shiftId) {
      return ref.watch(logbookRepositoryProvider).fetch(shiftId);
    });
