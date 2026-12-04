import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Error surfaced to the UI. FastAPI returns `{"detail": "..."}` (or a list of
/// validation errors under `detail`), which we turn into a readable message.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.technical});

  final String message;
  final int? statusCode;

  /// The server's original wording when [message] was rewritten for users.
  final String? technical;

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
    final friendly = friendlyPaymentMessage(detail);
    if (friendly != null) {
      debugPrint('Payment error ($status): $detail');
      return ApiException(friendly, statusCode: status, technical: detail);
    }
    return ApiException(detail, statusCode: status);
  }

  static const paymentsUnavailable =
      'Payments are temporarily unavailable. You have not been charged — '
      'please try again in a little while.';

  static const paymentUnconfirmed =
      'We couldn’t confirm your payment. If money left your account, please '
      'don’t pay again — contact support with your order or booking details '
      'and we’ll sort it out.';

  /// Turns the backend's payment-gateway errors (which can include raw
  /// Razorpay responses) into wording a devotee can act on. Returns null for
  /// anything else. Admin refund errors are left alone on purpose.
  @visibleForTesting
  static String? friendlyPaymentMessage(String detail) {
    final d = detail.toLowerCase();
    if (d.contains('refund')) return null;
    if (d.contains('verif') || d.contains('signature')) {
      return paymentUnconfirmed;
    }
    if (d.contains('payment not completed')) {
      return 'The payment wasn’t completed. Please try again.';
    }
    if (d.contains('razorpay') ||
        d.contains('payment gateway') ||
        d.contains('payment processing')) {
      return paymentsUnavailable;
    }
    return null;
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
