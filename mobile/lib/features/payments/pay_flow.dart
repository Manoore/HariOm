import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/widgets/common.dart';
import '../auth/application/auth_controller.dart';
import '../devotee/data/devotee_repository.dart';
import 'payment_gateway.dart';

/// Opens Razorpay for [intent] and, on success, calls [confirm] so the
/// backend can verify the payment (each flow has its own verify endpoint,
/// exactly like the web app). Returns true when everything succeeded.
Future<bool> payAndConfirm(
  BuildContext context,
  WidgetRef ref, {
  required PaymentIntent intent,
  required String description,
  required Future<void> Function(RazorpayResult result) confirm,
  String? contact,
}) async {
  if (!intent.requiresPayment) return true;
  if (intent.razorpayKey == null || intent.razorpayOrderId == null) {
    showSnack(
      context,
      'Payment gateway is not configured on the server.',
      error: true,
    );
    return false;
  }
  final user = ref.read(authControllerProvider).value;
  try {
    final result = await ref.read(paymentGatewayProvider).pay(
          RazorpayCheckout(
            key: intent.razorpayKey!,
            orderId: intent.razorpayOrderId!,
            amountPaise: intent.amountPaise,
            description: description,
            name: user?.name,
            email: user?.email,
            contact: contact ?? user?.phone,
          ),
        );
    await confirm(result);
    return true;
  } on PaymentCancelled {
    if (context.mounted) showSnack(context, 'Payment cancelled');
  } on PaymentFailed catch (e) {
    if (context.mounted) showSnack(context, e.message, error: true);
  } catch (e) {
    if (context.mounted) {
      showSnack(
        context,
        'Payment received but verification failed: '
        '${ApiException.messageOf(e)}. Please contact support.',
        error: true,
      );
    }
  }
  return false;
}
