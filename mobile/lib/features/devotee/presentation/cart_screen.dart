import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../shared/models.dart';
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
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  for (var n = 0; n < c.items.length; n++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _CartItemCard(
                        item: c.items[n],
                        onMinus: () => setQty(
                          c.items[n].productId,
                          c.items[n].quantity - 1,
                        ),
                        onPlus: c.items[n].quantity >= c.items[n].stock
                            ? null
                            : () => setQty(
                                c.items[n].productId,
                                c.items[n].quantity + 1,
                              ),
                      ).enter(index: n),
                    ),
                  const SizedBox(height: 4),
                  SoftCard(
                    child: Column(
                      children: [
                        SummaryRow(
                          '${context.tr('store.subtotal', 'Subtotal')} '
                          '(${_count(c.items)})',
                          rupees(c.total),
                        ),
                        const SummaryRow('Shipping & taxes', 'At checkout'),
                      ],
                    ),
                  ),
                ],
              ),
      ),
      bottomNavigationBar: cart.value?.items.isNotEmpty == true
          ? BottomActionBar(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('store.subtotal', 'Subtotal'),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          rupees(cart.value!.total),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 180,
                    child: GradientButton(
                      label: context.tr('store.checkout', 'Checkout'),
                      icon: Icons.arrow_forward_rounded,
                      onPressed: () => context.push('/devotee/checkout'),
                    ),
                  ),
                ],
              ),
            )
          : null,
    );
  }
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.item,
    required this.onMinus,
    required this.onPlus,
  });
  final CartItem item;
  final VoidCallback onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: 76,
              height: 76,
              child: AppImage(url: item.image),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  rupees(item.price),
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _Stepper(
                      quantity: item.quantity,
                      onMinus: onMinus,
                      onPlus: onPlus,
                    ),
                    const Spacer(),
                    Text(
                      rupees(item.subtotal),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.saffronDark,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact − qty + control.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.quantity,
    required this.onMinus,
    required this.onPlus,
  });
  final int quantity;
  final VoidCallback onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, VoidCallback? onTap, String tip) => Tooltip(
      message: tip,
      child: Pressable(
        onTap: onTap,
        scale: 0.85,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: onTap == null ? AppColors.border : null,
            gradient: onTap == null ? null : AppColors.saffronGradient,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: Colors.white),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(
            quantity <= 1 ? Icons.delete_outline_rounded : Icons.remove_rounded,
            onMinus,
            quantity <= 1 ? 'Remove' : 'Decrease',
          ),
          SizedBox(
            width: 32,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          btn(Icons.add_rounded, onPlus, 'Increase'),
        ],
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const _Section(
              icon: Icons.local_shipping_rounded,
              title: 'Delivery details',
            ),
            SoftCard(
              child: Column(
                children: [
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Full name',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: required,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                    validator: required,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _address,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Shipping address',
                      prefixIcon: Icon(Icons.home_outlined),
                    ),
                    validator: required,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _city,
                    decoration: const InputDecoration(
                      labelText: 'City',
                      prefixIcon: Icon(Icons.location_city_rounded),
                    ),
                    validator: required,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notes,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      prefixIcon: Icon(Icons.edit_note_rounded),
                    ),
                  ),
                ],
              ),
            ),
            if (cart != null) ...[
              const _Section(
                icon: Icons.receipt_long_rounded,
                title: 'Order summary',
              ),
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final i in cart.items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: AppImage(url: i.image),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${i.name} × ${i.quantity}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(rupees(i.subtotal)),
                          ],
                        ),
                      ),
                    const Divider(height: 20),
                    SummaryRow(
                      context.tr('store.subtotal', 'Subtotal'),
                      rupees(cart.total),
                      bold: true,
                    ),
                    if (fees != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Shipping, platform fee and '
                          '${str(asJson(fees['tax'])['label'], 'GST')} are '
                          'calculated by the server at payment.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.verified_user_rounded,
                  size: 15,
                  color: AppColors.success,
                ),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Secure payment via Razorpay (UPI, cards, netbanking).',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        child: GradientButton(
          label: context.tr('store.placeOrder', 'Place Order'),
          icon: Icons.lock_rounded,
          loading: _submitting,
          onPressed: _placeOrder,
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.saffronDark),
          const SizedBox(width: 8),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

String _count(List<CartItem> items) {
  final n = items.fold<int>(0, (a, i) => a + i.quantity);
  return n == 1 ? '1 item' : '$n items';
}
