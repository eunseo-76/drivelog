import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

enum ApiErrorKind { network, server, unknown }

// 서버 오류 응답의 한 줄 {"field", "code", "message"}
class ApiErrorItem {
  const ApiErrorItem({this.field, required this.code, required this.message});

  final String? field;
  final String code;
  final String message;

  factory ApiErrorItem.fromJson(Map<String, dynamic> json) {
    return ApiErrorItem(
      field: json['field'] as String?,
      code: json['code'] as String,
      message: json['message'] as String,
    );
  }
}

/// 앱이 다루는 요청 실패. DioException을 이걸로 바꿔서 쓴다.
class ApiError implements Exception {
  const ApiError({required this.kind, this.statusCode, this.items = const []});

  final ApiErrorKind kind;
  final int? statusCode;
  final List<ApiErrorItem> items;

  bool hasCode(String code) => items.any((item) => item.code == code);

  factory ApiError.fromDio(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return const ApiError(kind: ApiErrorKind.network);
      case DioExceptionType.badResponse:
        return ApiError(
          kind: ApiErrorKind.server,
          statusCode: e.response?.statusCode,
          items: _parseItems(e.response?.data),
        );
      case DioExceptionType.unknown:
        if (e.error is SocketException || e.error is HttpException) {
          return const ApiError(kind: ApiErrorKind.network);
        }
        return const ApiError(kind: ApiErrorKind.unknown);
      default:
        return const ApiError(kind: ApiErrorKind.unknown);
    }
  }
}

/// 응답 본문에서 errors 목록을 꺼낸다.
List<ApiErrorItem> _parseItems(data) {
  if (data is! Map<String, dynamic>) return [];
  final errors = data['errors'];
  if (errors is! List) return [];
  return errors
      .whereType<Map<String, dynamic>>()
      .map(ApiErrorItem.fromJson)
      .toList();
}
