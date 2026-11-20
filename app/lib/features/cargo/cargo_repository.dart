import 'package:dio/dio.dart';
import 'package:drivelog/core/api/api_client.dart';
import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/features/cargo/cargo_models.dart';
import 'package:drivelog/features/shift/shift_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CargoRepository {
  CargoRepository(this._dio);

  final Dio _dio;

  /// 이 차에 실려 있는 물건
  Future<List<Cargo>> fetchLoaded(String vehicleId) async {
    try {
      final response = await _dio.get(
        'cargos/loaded/',
        queryParameters: {'vehicle': vehicleId},
      );
      return (response.data as List)
          .map((item) => Cargo.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 이 근무에서 인수나 인계가 있었던 물건. 기록 목록을 함께 받는다.
  Future<List<Cargo>> fetchShiftCargos(String shiftId) async {
    try {
      final response = await _dio.get(
        'cargos/',
        queryParameters: {'shift': shiftId},
      );
      return (response.data as List)
          .map((item) => Cargo.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 인수 취소. 물건과 그 물건의 인계 기록까지 지운다.
  Future<void> cancelPickUp(Cargo cargo) async {
    try {
      await _dio.delete(
        'cargos/${cargo.id}/',
        queryParameters: {'version': cargo.version},
      );
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 인계 취소. 물건은 다시 실린 물건이 된다.
  Future<void> cancelDropOff(CargoEvent event) async {
    try {
      await _dio.delete(
        'cargo-events/${event.id}/',
        queryParameters: {'version': event.version},
      );
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 인수. 물건과 인수 기록을 함께 만든다. 같은 id로 다시 보내면 200.
  Future<void> pickUp({
    required String id,
    required String eventId,
    required String stopId,
    required DateTime recordedAt,
    required String customerId,
    required String requesterId,
    required String itemTypeId,
    required String? processId,
    required int? lotCount,
    required int? qty,
    required int? carts,
    required String? destinationId,
    required bool usedSuggestion,
  }) async {
    try {
      await _dio.post(
        'cargos/',
        data: {
          'id': id,
          'event_id': eventId,
          'stop': stopId,
          'recorded_at': recordedAt.toUtc().toIso8601String(),
          'customer': customerId,
          'requester': requesterId,
          'item_type': itemTypeId,
          'process': processId,
          'lot_count': lotCount,
          'qty': qty,
          'carts': carts,
          'destination': destinationId,
          'used_suggestion': usedSuggestion,
        },
      );
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 인계. kind는 dropoff(전체) 또는 partial_dropoff(일부). 같은 id로 다시 보내면 200.
  Future<void> dropOff({
    required String id,
    required String cargoId,
    required String stopId,
    required String kind,
    required DateTime recordedAt,
    int? lotCount,
    int? qty,
  }) async {
    try {
      await _dio.post(
        'cargo-events/',
        data: {
          'id': id,
          'cargo': cargoId,
          'stop': stopId,
          'kind': kind,
          'lot_count': lotCount,
          'qty': qty,
          'recorded_at': recordedAt.toUtc().toIso8601String(),
        },
      );
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }
}

final cargoRepositoryProvider = Provider<CargoRepository>((ref) {
  return CargoRepository(ref.watch(dioProvider));
});

/// 진행 중인 근무의 차에 실린 물건. 근무가 없으면 빈 목록.
final loadedCargosProvider = FutureProvider<List<Cargo>>((ref) async {
  final shift = await ref.watch(currentShiftProvider.future);
  if (shift == null) return const [];
  return ref.watch(cargoRepositoryProvider).fetchLoaded(shift.vehicleId);
});

/// 진행 중인 근무에서 인수·인계한 물건. 근무가 없으면 빈 목록.
final shiftCargosProvider = FutureProvider<List<Cargo>>((ref) async {
  final shift = await ref.watch(currentShiftProvider.future);
  if (shift == null) return const [];
  return ref.watch(cargoRepositoryProvider).fetchShiftCargos(shift.id);
});

/// 인수·인계·취소 뒤에 물건 목록 둘을 새로 받는다.
void refreshCargos(WidgetRef ref) {
  ref.invalidate(loadedCargosProvider);
  ref.invalidate(shiftCargosProvider);
}
