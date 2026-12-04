import 'package:dio/dio.dart';

/// Structured error mapped from GHARSEWA's backend error envelope or network failures.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.field,
    this.statusCode,
    this.isOffline = false,
  });

  final String code;
  final String message;
  final String? field;
  final int? statusCode;
  final bool isOffline;

  factory ApiException.fromDioException(DioException error) {
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return const ApiException(
        code: 'NETWORK_ERROR',
        message: 'Unable to reach GHARSEWA server. Check your internet connection and try again.',
        isOffline: true,
      );
    }

    final responseData = error.response?.data;
    final statusCode = error.response?.statusCode;
    if (responseData is Map<String, dynamic>) {
      final errObj = responseData['error'];
      if (errObj is Map<String, dynamic>) {
        return ApiException(
          code: (errObj['code'] ?? 'API_ERROR').toString(),
          message: (errObj['message'] ?? 'Something went wrong.').toString(),
          field: errObj['field']?.toString(),
          statusCode: statusCode,
        );
      }
    }

    final detail = error.message ?? error.error?.toString();
    final fallbackMessage = (detail != null && detail.isNotEmpty)
        ? detail
        : (statusCode != null
            ? 'Server returned status $statusCode.'
            : 'Unexpected server error occurred.');

    return ApiException(
      code: 'HTTP_${statusCode ?? "UNKNOWN"}',
      message: fallbackMessage,
      statusCode: statusCode,
    );
  }

  @override
  String toString() => 'ApiException($code: $message)';
}
