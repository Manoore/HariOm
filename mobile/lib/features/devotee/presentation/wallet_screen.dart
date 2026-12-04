import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../shared/models.dart';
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
      if (ok && mounted) {
        showSnack(context, 'Wallet recharged with ${rupees(amount)}');
      }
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
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: AsyncView(
              value: wallet,
              onRetry: () => ref.invalidate(walletProvider),
              loading: const Skeleton(height: 190, radius: AppTheme.radius),
              data: (w) => _BalanceCard(wallet: w).enter(),
            ),
          ),
          const SectionHeader('Add money'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.6,
              children: [
                for (final p in presets)
                  _AmountTile(
                    label: rupees(p),
                    popular: p == 500,
                    onTap: _busy ? null : () => _recharge(p),
                  ),
                _AmountTile(
                  label: 'Other',
                  icon: Icons.edit_rounded,
                  onTap: _busy ? null : () => _custom(min),
                ),
              ],
            ),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(4)),
                child: LinearProgressIndicator(minHeight: 4),
              ),
            ),
          const SectionHeader('Transactions'),
          AsyncView(
            value: txns,
            onRetry: () => ref.invalidate(_transactionsProvider),
            data: (t) {
              final list = asJsonList(t['transactions']);
              if (list.isEmpty) {
                return const EmptyState(
                  icon: Icons.receipt_long_rounded,
                  message: 'No transactions yet',
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SoftCard(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      for (var i = 0; i < list.length; i++) ...[
                        if (i > 0)
                          const Divider(height: 1, indent: 70, endIndent: 16),
                        _TxnRow(txn: list[i]),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.wallet});
  final Wallet wallet;

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, double v, IconData icon) => Expanded(
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.white60),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 11, color: Colors.white60),
                ),
                Text(
                  rupees(v),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppColors.cosmicGradient,
        borderRadius: BorderRadius.circular(AppTheme.radius + 4),
        boxShadow: AppColors.softShadow(AppColors.indigo),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -10,
            top: -14,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 90,
              color: Colors.white.withValues(alpha: 0.07),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.account_balance_wallet_rounded,
                    color: AppColors.gold,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Divine Wallet',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                rupees(wallet.balance),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),
              if (wallet.freeMinutes > 0) ...[
                const SizedBox(height: 6),
                Pill(
                  label: '${wallet.freeMinutes} free consultation minutes',
                  icon: Icons.card_giftcard_rounded,
                  color: AppColors.gold,
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  stat(
                    'Added',
                    wallet.totalRecharged,
                    Icons.south_west_rounded,
                  ),
                  stat('Spent', wallet.totalSpent, Icons.north_east_rounded),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AmountTile extends StatelessWidget {
  const _AmountTile({
    required this.label,
    required this.onTap,
    this.icon,
    this.popular = false,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool popular;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: popular
              ? Border.all(color: AppColors.saffron, width: 1.6)
              : null,
          boxShadow: AppColors.softShadow(),
        ),
        child: Stack(
          children: [
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon ?? Icons.add_rounded,
                    size: 16,
                    color: AppColors.saffronDark,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            if (popular)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: const BoxDecoration(
                    gradient: AppColors.saffronGradient,
                    borderRadius: BorderRadius.only(
                      topRight: Radius.circular(14),
                      bottomLeft: Radius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Popular',
                    style: TextStyle(
                      fontSize: 9,
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TxnRow extends StatelessWidget {
  const _TxnRow({required this.txn});
  final Json txn;

  @override
  Widget build(BuildContext context) {
    final credit = str(txn['type']) == 'wallet_recharge';
    final color = credit ? AppColors.success : AppColors.saffronDark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          IconBubble(
            icon: credit ? Icons.south_west_rounded : Icons.north_east_rounded,
            color: color,
            size: 40,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  str(txn['label']),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  dateTime(date(txn['date'])),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${credit ? '+' : '−'}${rupees(dbl(txn['amount']).abs())}',
            style: TextStyle(fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }
}
