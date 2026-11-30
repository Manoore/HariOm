import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../payments/pay_flow.dart';
import '../application/devotee_providers.dart';
import '../data/devotee_repository.dart';

final _transactionsProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.watch(devoteeRepositoryProvider).transactions(),
);

final _consultSettingsProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.watch(devoteeRepositoryProvider).consultationSettings(),
);

/// Wallet balance + Razorpay recharge (`components/Wallet/WalletComponents.js`).
class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  bool _busy = false;

  Future<void> _recharge(double amount) async {
    setState(() => _busy = true);
    final repo = ref.read(devoteeRepositoryProvider);
    try {
      final intent = await repo.createRecharge(amount);
      if (!mounted) return;
      final ok = await payAndConfirm(
        context,
        ref,
        intent: intent,
        description: 'Wallet recharge',
        confirm: (r) => repo.confirmRecharge(amount, r.paymentId),
      );
      if (ok && mounted) showSnack(context, 'Wallet recharged with ${rupees(amount)}');
      ref
        ..invalidate(walletProvider)
        ..invalidate(_transactionsProvider);
    } catch (e) {
      if (mounted) showSnack(context, ApiException.messageOf(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _custom(double min) async {
    final v = await promptText(
      context,
      title: 'Recharge amount (₹)',
      hint: 'Minimum ${rupees(min)}',
      keyboardType: TextInputType.number,
    );
    final amount = double.tryParse(v ?? '');
    if (amount == null) return;
    if (amount < min) {
      if (mounted) {
        showSnack(context, 'Minimum recharge is ${rupees(min)}', error: true);
      }
      return;
    }
    await _recharge(amount);
  }

  @override
  Widget build(BuildContext context) {
    final wallet = ref.watch(walletProvider);
    final txns = ref.watch(_transactionsProvider);
    final min = dbl(
      ref.watch(_consultSettingsProvider).value?['min_recharge_amount'],
      100,
    );
    final presets = {min < 100 ? 100.0 : min, 250.0, 500.0, 1000.0}.toList()
      ..sort();

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('nav.wallet', 'Wallet'))),
      body: RefreshableList(
        onRefresh: () async {
          ref
            ..invalidate(walletProvider)
            ..invalidate(_transactionsProvider);
        },
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: AsyncView(
              value: wallet,
              onRetry: () => ref.invalidate(walletProvider),
              data: (w) => Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.cosmicBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Balance',
                      style: TextStyle(color: Colors.white70),
                    ),
                    Text(
                      rupees(w.balance),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (w.freeMinutes > 0)
                      Text(
                        '+ ${w.freeMinutes} free consultation minutes',
                        style: const TextStyle(color: AppColors.gold),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in presets)
                  ActionChip(
                    label: Text('+ ${rupees(p)}'),
                    onPressed: _busy ? null : () => _recharge(p),
                  ),
                ActionChip(
                  label: const Text('Other amount'),
                  onPressed: _busy ? null : () => _custom(min),
                ),
              ],
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          const SectionTitle('Transactions'),
          AsyncView(
            value: txns,
            onRetry: () => ref.invalidate(_transactionsProvider),
            data: (t) {
              final list = asJsonList(t['transactions']);
              if (list.isEmpty) {
                return const EmptyState(message: 'No transactions yet');
              }
              return Column(
                children: [
                  for (final x in list)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        str(x['type']) == 'wallet_recharge'
                            ? Icons.add_circle_outline
                            : Icons.remove_circle_outline,
                        color: str(x['type']) == 'wallet_recharge'
                            ? AppColors.success
                            : AppColors.saffronDark,
                      ),
                      title: Text(str(x['label'])),
                      subtitle: Text(dateTime(date(x['date']))),
                      trailing: Text(rupees(dbl(x['amount']))),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
