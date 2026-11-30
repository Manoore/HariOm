import 'package:dio/dio.dart';

/// Error surfaced to the UI. FastAPI returns `{"detail": "..."}` (or a list of
/// validation errors under `detail`), which we turn into a readable message.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;
  bool get isNotFound => statusCode == 404;

  factory ApiException.fromDio(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    String? detail;
    if (data is Map) {
      final d = data['detail'];
      if (d is String) {
        detail = d;
      } else if (d is List && d.isNotEmpty) {
        detail = d
            .map((x) => x is Map ? (x['msg'] ?? x.toString()) : x.toString())
            .join('\n');
      } else if (data['message'] is String) {
        detail = data['message'] as String;
      }
    }
    if (detail == null) {
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          detail = 'The server took too long to respond. Please try again.';
        case DioExceptionType.connectionError:
          detail = 'Could not reach the server. Check your connection.';
        default:
          detail = status != null
              ? 'Request failed ($status)'
              : 'Something went wrong. Please try again.';
      }
    }
    return ApiException(detail, statusCode: status);
  }

  static String messageOf(Object error) {
    if (error is ApiException) return error.message;
    if (error is DioException) return ApiException.fromDio(error).message;
    final s = error.toString();
    return s.startsWith('Exception: ') ? s.substring(11) : s;
  }

  @override
  String toString() => message;
}
