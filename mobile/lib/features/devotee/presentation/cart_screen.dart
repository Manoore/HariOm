import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../auth/application/auth_controller.dart';
import '../../payments/pay_flow.dart';
import '../application/devotee_providers.dart';
import '../data/devotee_repository.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final repo = ref.read(devoteeRepositoryProvider);

    Future<void> setQty(String id, int q) async {
      final ok = await runWithFeedback(context, () => repo.updateCart(id, q));
      if (ok) ref.invalidate(cartProvider);
    }

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('store.cart', 'Cart'))),
      body: AsyncView(
        value: cart,
        onRetry: () => ref.invalidate(cartProvider),
        data: (c) => c.items.isEmpty
            ? EmptyState(
                icon: Icons.shopping_bag_outlined,
                message: context.tr('store.emptyCart', 'Your cart is empty'),
              )
            : Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final i in c.items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            i.name,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                          Text(rupees(i.price)),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle_outline),
                                      onPressed: () =>
                                          setQty(i.productId, i.quantity - 1),
                                    ),
                                    Text('${i.quantity}'),
                                    IconButton(
                                      icon: const Icon(Icons.add_circle_outline),
                                      onPressed: i.quantity >= i.stock
                                          ? null
                                          : () => setQty(
                                                i.productId,
                                                i.quantity + 1,
                                              ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${context.tr('store.subtotal', 'Subtotal')}: '
                              '${rupees(c.total)}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          FilledButton(
                            onPressed: () => context.push('/devotee/checkout'),
                            child: Text(
                              context.tr('store.checkout', 'Checkout'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

final _feesProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.watch(devoteeRepositoryProvider).feesAndTaxes(),
);

/// Shipping details → `POST /api/checkout` → Razorpay →
/// `POST /api/razorpay/verify` (`components/Checkout/CheckoutComponents.js`).
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController();
  late final _phone = TextEditingController();
  late final _address = TextEditingController();
  late final _city = TextEditingController();
  final _notes = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final u = ref.read(authControllerProvider).value;
    _name.text = u?.name ?? '';
    _phone.text = u?.phone ?? '';
    _address.text = u?.address ?? '';
    _city.text = u?.city ?? '';
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _address, _city, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _placeOrder() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _submitting = true);
    final repo = ref.read(devoteeRepositoryProvider);
    try {
      final intent = await repo.checkout(
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        address: _address.text.trim(),
        city: _city.text.trim(),
        notes: _notes.text.trim(),
      );
      if (!mounted) return;
      final ok = await payAndConfirm(
        context,
        ref,
        intent: intent,
        description: 'Order #${intent.orderNumber ?? ''}',
        contact: _phone.text.trim(),
        confirm: (r) => repo.verifyOrderPayment(
          orderId: intent.referenceId,
          razorpayOrderId: r.orderId,
          razorpayPaymentId: r.paymentId,
          razorpaySignature: r.signature,
        ),
      );
      ref.invalidate(cartProvider);
      if (!mounted) return;
      if (ok) {
        showSnack(context, 'Payment successful! Order confirmed.');
        context.go('/devotee/orders');
      }
    } catch (e) {
      if (mounted) showSnack(context, ApiException.messageOf(e), error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider).value;
    final fees = ref.watch(_feesProvider).value;

    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? 'Required' : null;

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('store.checkout', 'Checkout'))),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Full name'),
              validator: required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone'),
              validator: required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Shipping address'),
              validator: required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _city,
              decoration: const InputDecoration(labelText: 'City'),
              validator: required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            const SizedBox(height: 20),
            if (cart != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final i in cart.items)
                        Text('${i.name} × ${i.quantity}  ${rupees(i.subtotal)}'),
                      const Divider(),
                      Text(
                        '${context.tr('store.subtotal', 'Subtotal')}: '
                        '${rupees(cart.total)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (fees != null)
                        Text(
                          'Shipping, platform fee and '
                          '${str(asJson(fees['tax'])['label'], 'GST')} are '
                          'calculated by the server at payment.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _submitting ? null : _placeOrder,
              child: _submitting
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(context.tr('store.placeOrder', 'Place Order')),
            ),
            const SizedBox(height: 8),
            const Text(
              'Secure payment via Razorpay (UPI, cards, netbanking).',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
