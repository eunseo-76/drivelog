import 'package:dio/dio.dart';
import 'package:drivelog/core/api/api_client.dart';
import 'package:drivelog/core/api/api_error.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CargoRepository {
  CargoRepository(this._dio);

  final Dio _dio;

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
}

final cargoRepositoryProvider = Provider<CargoRepository>((ref) {
  return CargoRepository(ref.watch(dioProvider));
});
