import 'package:dio/dio.dart';
import 'package:drivelog/core/api/api_client.dart';
import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/features/analysis/analysis_filter.dart';
import 'package:drivelog/features/analysis/analysis_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

final _day = DateFormat('yyyy-MM-dd');

class AnalysisRepository {
  AnalysisRepository(this._dio);

  final Dio _dio;

  /// 고객사 탭: 위쪽 숫자 + 고객사별 숫자, 인수·인계 많은 순.
  Future<CustomerAnalysis> fetchCustomers(AnalysisFilter filter) async {
    try {
      final response = await _dio.get(
        'analysis/customers/',
        queryParameters: _query(filter),
      );
      return CustomerAnalysis.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 기사 탭: 기사별 근무 시간과 그 나눔, 근무 시간 많은 순.
  Future<List<DriverRow>> fetchDrivers(AnalysisFilter filter) async {
    try {
      final response = await _dio.get(
        'analysis/drivers/',
        queryParameters: _query(filter),
      );
      final data = response.data as Map<String, dynamic>;
      return [
        for (final item in data['drivers'] as List)
          DriverRow.fromJson(item as Map<String, dynamic>),
      ];
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 차량 탭: 차량별 계기판 km와 기사별 km, km 많은 순.
  Future<List<VehicleRow>> fetchVehicles(AnalysisFilter filter) async {
    try {
      final response = await _dio.get(
        'analysis/vehicles/',
        queryParameters: _query(filter),
      );
      final data = response.data as Map<String, dynamic>;
      return [
        for (final item in data['vehicles'] as List)
          VehicleRow.fromJson(item as Map<String, dynamic>),
      ];
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 고객사 상세: 요약, 날짜별 인수·인계, 도착한 곳, 품목·공정별.
  Future<CustomerDetail> fetchCustomerDetail(
    String customerId,
    AnalysisFilter filter,
  ) async {
    try {
      final response = await _dio.get(
        'analysis/customers/$customerId/',
        queryParameters: _query(filter),
      );
      return CustomerDetail.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 기사 상세: 근무 시간과 나눔, km, 날짜별, 근무 목록.
  Future<DriverDetail> fetchDriverDetail(
    String driverId,
    AnalysisFilter filter,
  ) async {
    try {
      final response = await _dio.get(
        'analysis/drivers/$driverId/',
        queryParameters: _query(filter),
      );
      return DriverDetail.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 차량 상세: 계기판 km, 기사별, 근무 시간과 나눔, 날짜별 km, 운행기록부.
  Future<VehicleDetail> fetchVehicleDetail(
    String vehicleId,
    AnalysisFilter filter,
  ) async {
    try {
      final response = await _dio.get(
        'analysis/vehicles/$vehicleId/',
        queryParameters: _query(filter),
      );
      return VehicleDetail.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  Map<String, String> _query(AnalysisFilter filter) => {
    'start': _day.format(filter.period.start),
    'end': _day.format(filter.period.end),
    'vehicle': ?filter.vehicleId,
  };
}

final analysisRepositoryProvider = Provider<AnalysisRepository>(
  (ref) => AnalysisRepository(ref.watch(dioProvider)),
);

/// 조건별 고객사 탭. 화면을 떠나면 버린다.
final customerAnalysisProvider = FutureProvider.autoDispose
    .family<CustomerAnalysis, AnalysisFilter>(
      (ref, filter) =>
          ref.watch(analysisRepositoryProvider).fetchCustomers(filter),
    );

/// 조건별 기사 탭. 화면을 떠나면 버린다.
final driverAnalysisProvider = FutureProvider.autoDispose
    .family<List<DriverRow>, AnalysisFilter>(
      (ref, filter) =>
          ref.watch(analysisRepositoryProvider).fetchDrivers(filter),
    );

/// 조건별 차량 탭. 화면을 떠나면 버린다.
final vehicleAnalysisProvider = FutureProvider.autoDispose
    .family<List<VehicleRow>, AnalysisFilter>(
      (ref, filter) =>
          ref.watch(analysisRepositoryProvider).fetchVehicles(filter),
    );

/// 조건별 고객사 상세. 화면을 떠나면 버린다.
final customerDetailProvider = FutureProvider.autoDispose
    .family<CustomerDetail, ({String customerId, AnalysisFilter filter})>(
      (ref, key) => ref
          .watch(analysisRepositoryProvider)
          .fetchCustomerDetail(key.customerId, key.filter),
    );

/// 조건별 기사 상세. 화면을 떠나면 버린다.
final driverDetailProvider = FutureProvider.autoDispose
    .family<DriverDetail, ({String driverId, AnalysisFilter filter})>(
      (ref, key) => ref
          .watch(analysisRepositoryProvider)
          .fetchDriverDetail(key.driverId, key.filter),
    );

/// 조건별 차량 상세. 화면을 떠나면 버린다.
final vehicleDetailProvider = FutureProvider.autoDispose
    .family<VehicleDetail, ({String vehicleId, AnalysisFilter filter})>(
      (ref, key) => ref
          .watch(analysisRepositoryProvider)
          .fetchVehicleDetail(key.vehicleId, key.filter),
    );
