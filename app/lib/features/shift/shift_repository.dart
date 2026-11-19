import 'package:dio/dio.dart';
import 'package:drivelog/core/api/api_client.dart';
import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/shift/shift_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 근무 관련 서버 요청.
class ShiftRepository {
  ShiftRepository(this._dio);

  final Dio _dio;

  /// 진행 중인 근무. 없으면 null.
  Future<Shift?> fetchOpen() async {
    try {
      final response = await _dio.get(
        'shifts/',
        queryParameters: {'open': 'true'},
      );
      return (response.data as List)
          .map((item) => Shift.fromJson(item as Map<String, dynamic>))
          .firstOrNull;
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 이 근무의 정차. 도착 순서대로.
  Future<List<Stop>> fetchStops(String shiftId) async {
    try {
      final response = await _dio.get(
        'stops/',
        queryParameters: {'shift': shiftId},
      );
      return (response.data as List)
          .map((item) => Stop.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 이 근무의 회차. 시작 순서대로.
  Future<List<Run>> fetchRuns(String shiftId) async {
    try {
      final response = await _dio.get(
        'runs/',
        queryParameters: {'shift': shiftId},
      );
      return (response.data as List)
          .map((item) => Run.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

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

  /// 도착을 기록한다. 같은 id로 다시 보내면 서버가 기존 정차를 돌려준다.
  Future<Stop> arrive({
    required String id,
    required String shiftId,
    required String placeId,
    required String arriveSource,
    required DateTime arrivedAt,
  }) async {
    try {
      final response = await _dio.post(
        'stops/',
        data: {
          'id': id,
          'shift': shiftId,
          'place': placeId,
          'arrive_source': arriveSource,
          'arrived_at': arrivedAt.toUtc().toIso8601String(),
        },
      );
      return Stop.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 근무 시작 직후 기지 도착 (ADR 0006). 도착 시각 = 근무 시작 시각.
  Future<Stop> arriveAtBase({
    required String id,
    required Shift shift,
    required Place base,
  }) {
    return arrive(
      id: id,
      shiftId: shift.id,
      placeId: base.id,
      arriveSource: 'manual',
      arrivedAt: shift.startedAt,
    );
  }

  /// 근무를 끝낸다. 열린 정차와 회차는 서버가 같은 시각으로 닫는다.
  Future<Shift> end({
    required String shiftId,
    required DateTime endedAt,
    required int endKm,
  }) async {
    try {
      final response = await _dio.post(
        'shifts/$shiftId/end/',
        data: {'ended_at': endedAt.toUtc().toIso8601String(), 'end_km': endKm},
      );
      return Shift.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 근무 시작 취소(ADR 0010). 출발·인수·인계가 없는 근무만.
  Future<void> cancel(Shift shift) async {
    try {
      await _dio.delete(
        'shifts/${shift.id}/',
        queryParameters: {'version': shift.version},
      );
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 출발을 기록한다. 기지에서 출발하면 서버가 새 회차를 시작한다.
  Future<Stop> depart({
    required String stopId,
    required DateTime departedAt,
  }) async {
    try {
      final response = await _dio.post(
        'stops/$stopId/depart/',
        data: {'departed_at': departedAt.toUtc().toIso8601String()},
      );
      return Stop.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 정차 장소를 고친다. 그 사이 다른 곳에서 고쳤으면 409 version_conflict.
  Future<Stop> changeStopPlace({
    required Stop stop,
    required String placeId,
  }) async {
    try {
      final response = await _dio.patch(
        'stops/${stop.id}/',
        data: {'version': stop.version, 'place': placeId},
      );
      return Stop.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 정차를 지운다(도착 취소).
  Future<void> deleteStop(Stop stop) async {
    try {
      await _dio.delete(
        'stops/${stop.id}/',
        queryParameters: {'version': stop.version},
      );
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }
}

final shiftRepositoryProvider = Provider<ShiftRepository>((ref) {
  return ShiftRepository(ref.watch(dioProvider));
});

/// 지금 계정의 진행 중인 근무. 계정이 바뀌면 다시 받는다.
final currentShiftProvider = FutureProvider<Shift?>((ref) async {
  final account = ref.watch(currentAccountProvider);
  if (account == null) return null;
  return ref.watch(shiftRepositoryProvider).fetchOpen();
});

/// 운행 홈 상태. 진행 중인 근무가 없으면 null.
final shiftProgressProvider = FutureProvider<ShiftProgress?>((ref) async {
  final shift = await ref.watch(currentShiftProvider.future);
  if (shift == null) return null;
  final repository = ref.watch(shiftRepositoryProvider);
  final stops = await repository.fetchStops(shift.id);
  final runs = await repository.fetchRuns(shift.id);
  return ShiftProgress(shift: shift, stops: stops, runs: runs);
});
