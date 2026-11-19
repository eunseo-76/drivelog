import 'package:dio/dio.dart';
import 'package:drivelog/core/api/api_client.dart';
import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/features/logbook/logbook_models.dart';
import 'package:drivelog/features/shift/shift_models.dart';
import 'package:drivelog/features/shift/shift_repository.dart';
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

  /// 그 달의 내 근무. month는 '2026-11'.
  Future<List<ShiftListItem>> fetchMonth(String month) async {
    try {
      final response = await _dio.get(
        'shifts/',
        queryParameters: {'month': month},
      );
      return (response.data as List)
          .map((item) => ShiftListItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 가장 최근 근무. 근무가 하나도 없으면 null(서버 404).
  Future<Shift?> fetchLatest() async {
    try {
      final response = await _dio.get('shifts/latest/');
      return Shift.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final error = ApiError.fromDio(e);
      if (error.statusCode == 404) return null;
      throw error;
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

/// 오늘 탭: 진행 중인 근무, 없으면 가장 최근 근무.
final todayShiftProvider = FutureProvider.autoDispose<Shift?>((ref) async {
  final current = await ref.watch(currentShiftProvider.future);
  return current ?? await ref.watch(logbookRepositoryProvider).fetchLatest();
});

/// 달('2026-11')별 내 근무 목록.
final monthShiftsProvider = FutureProvider.autoDispose
    .family<List<ShiftListItem>, String>((ref, month) {
      return ref.watch(logbookRepositoryProvider).fetchMonth(month);
    });
