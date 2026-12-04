import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

/// Options for one Razorpay checkout. Amount is in paise.
class RazorpayCheckout {
  const RazorpayCheckout({
    required this.key,
    required this.orderId,
    required this.amountPaise,
    required this.description,
    this.currency = 'INR',
    this.name,
    this.email,
    this.contact,
  });

  final String key;
  final String orderId;
  final int amountPaise;
  final String description;
  final String currency;
  final String? name;
  final String? email;
  final String? contact;

  Map<String, dynamic> toOptions() => {
        'key': key,
        'amount': amountPaise,
        'currency': currency,
        'name': 'Divine App',
        'description': description,
        'order_id': orderId,
        'prefill': {
          'name': ?name,
          'email': ?email,
          'contact': ?contact,
        },
        'theme': {'color': '#FF9933'},
      };
}

class RazorpayResult {
  const RazorpayResult({
    required this.paymentId,
    required this.orderId,
    required this.signature,
  });
  final String paymentId;
  final String orderId;
  final String signature;
}

class PaymentCancelled implements Exception {
  const PaymentCancelled([this.message = 'Payment cancelled']);
  final String message;
  @override
  String toString() => message;
}

class PaymentFailed implements Exception {
  const PaymentFailed(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class PaymentGateway {
  /// Opens checkout and completes with the payment ids, or throws
  /// [PaymentCancelled] / [PaymentFailed].
  Future<RazorpayResult> pay(RazorpayCheckout checkout);
}

final paymentGatewayProvider = Provider<PaymentGateway>((ref) {
  final gateway = RazorpayGateway();
  ref.onDispose(gateway.dispose);
  return gateway;
});

/// `razorpay_flutter` wrapper turning its event callbacks into a Future.
class RazorpayGateway implements PaymentGateway {
  Razorpay? _razorpay;
  Completer<RazorpayResult>? _pending;

  Razorpay get _rp {
    final existing = _razorpay;
    if (existing != null) return existing;
    final r = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onSuccess)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _onError)
      ..on(Razorpay.EVENT_EXTERNAL_WALLET, _onWallet);
    _razorpay = r;
    return r;
  }

  @override
  Future<RazorpayResult> pay(RazorpayCheckout checkout) {
    if (_pending != null && !_pending!.isCompleted) {
      _pending!.completeError(const PaymentCancelled());
    }
    final c = Completer<RazorpayResult>();
    _pending = c;
    _rp.open(checkout.toOptions());
    return c.future;
  }

  void _onSuccess(PaymentSuccessResponse r) {
    _pending?.complete(
      RazorpayResult(
        paymentId: r.paymentId ?? '',
        orderId: r.orderId ?? '',
        signature: r.signature ?? '',
      ),
    );
    _pending = null;
  }

  void _onError(PaymentFailureResponse r) {
    final err = r.code == Razorpay.PAYMENT_CANCELLED
        ? const PaymentCancelled()
        : PaymentFailed(r.message ?? 'Payment failed');
    _pending?.completeError(err);
    _pending = null;
  }

  void _onWallet(ExternalWalletResponse r) {
    _pending?.completeError(
      PaymentFailed('External wallet ${r.walletName ?? ''} is not supported.'),
    );
    _pending = null;
  }

  void dispose() => _razorpay?.clear();
}
