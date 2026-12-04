import 'package:flutter_test/flutter_test.dart';
import 'package:hariom_app/core/api/api_exception.dart';

void main() {
  String? f(String s) => ApiException.friendlyPaymentMessage(s);

  test('gateway start failures say nothing was charged', () {
    for (final s in [
      'Razorpay order creation failed: Razorpay API error: '
          '{"error":{"code":"BAD_REQUEST_ERROR","description":"Authentication failed"}}',
      'Failed to create Razorpay order',
      'Payment gateway not configured',
      'Razorpay credentials not configured',
      'Payment processing error: timeout',
    ]) {
      expect(f(s), ApiException.paymentsUnavailable, reason: s);
    }
  });

  test('verification failures warn against paying twice', () {
    for (final s in [
      'Payment verification failed: bad id',
      'Could not verify payment: boom',
      'Invalid payment signature',
      'Payment not verified',
    ]) {
      expect(f(s), ApiException.paymentUnconfirmed, reason: s);
    }
  });

  test('other errors and admin refunds keep their text', () {
    expect(f('Razorpay refund failed: x'), isNull);
    expect(f('Cart is empty'), isNull);
    expect(f('Insufficient stock for Brass Diya Set'), isNull);
  });
}
