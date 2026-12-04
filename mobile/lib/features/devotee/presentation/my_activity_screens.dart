import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models.dart';
import '../application/devotee_providers.dart';
import '../data/devotee_repository.dart';

/// `pages/dashboards/devotee/components/MyActivityTab.js` — bookings.
class MyBookingsScreen extends ConsumerWidget {
  const MyBookingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(myBookingsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('nav.bookings', 'My Bookings'))),
      body: AsyncView(
        value: value,
        onRetry: () => ref.invalidate(myBookingsProvider),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.event_busy,
                message: 'No bookings yet. Find a priest to book a puja.',
              )
            : RefreshableList(
                onRefresh: () => ref.refresh(myBookingsProvider.future),
                padding: const EdgeInsets.all(16),
                children: [
                  for (final b in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _BookingCard(b),
                    ),
                ],
              ),
      ),
    );
  }
}

class _BookingCard extends ConsumerWidget {
  const _BookingCard(this.b);
  final Booking b;

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(devoteeRepositoryProvider);
    String message = 'Cancel this booking?';
    try {
      final p = await repo.cancellationPreview(b.id);
      final refund = p['refund_amount'];
      final pct = p['refund_percentage'];
      final policy = strOrNull(p['policy_message']);
      if (refund != null) {
        message = 'You will be refunded ${rupees(dbl(refund))}'
            '${pct != null ? ' (${str(pct)}%)' : ''}.'
            '${policy != null ? '\n$policy' : ''}';
      }
    } catch (_) {}
    if (!context.mounted) return;
    final ok = await confirmDialog(
      context,
      title: 'Cancel booking',
      message: message,
      confirmLabel: 'Cancel booking',
    );
    if (!ok || !context.mounted) return;
    final done = await runWithFeedback(
      context,
      () => repo.cancelBooking(b.id),
      success: 'Booking cancelled',
    );
    if (done) ref.invalidate(myBookingsProvider);
  }

  Future<void> _review(BuildContext context, WidgetRef ref) async {
    var rating = 5;
    final comment = TextEditingController();
    final submit = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Rate this puja'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 1; i <= 5; i++)
                    IconButton(
                      icon: Icon(
                        i <= rating ? Icons.star : Icons.star_border,
                        color: AppColors.gold,
                      ),
                      onPressed: () => setState(() => rating = i),
                    ),
                ],
              ),
              TextField(
                controller: comment,
                maxLines: 3,
                decoration: const InputDecoration(hintText: 'Your review'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
    if (submit != true || !context.mounted) return;
    await runWithFeedback(
      context,
      () => ref
          .read(devoteeRepositoryProvider)
          .reviewBooking(b.id, rating, comment.text.trim()),
      success: 'Thank you for your review',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canCancel = b.status == 'pending' || b.status == 'confirmed';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    b.serviceName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                StatusChip(b.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(b.priestName),
            Text(
              '${shortDate(b.bookingDate)}'
              '${b.slotStart != null ? ', ${b.slotStart}–${b.slotEnd ?? ''}' : ''}'
              ' · ${titleCase(b.bookingType)} · ${rupees(b.price)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (b.samagri.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Samagri: ${b.samagri.join(', ')}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (canCancel || b.status == 'completed')
              Align(
                alignment: Alignment.centerRight,
                child: canCancel
                    ? TextButton(
                        onPressed: () => _cancel(context, ref),
                        child: const Text('Cancel'),
                      )
                    : TextButton(
                        onPressed: () => _review(context, ref),
                        child: const Text('Write a review'),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class MyOrdersScreen extends ConsumerWidget {
  const MyOrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(myOrdersProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('nav.orders', 'My Orders'))),
      body: AsyncView(
        value: value,
        onRetry: () => ref.invalidate(myOrdersProvider),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.receipt_long_outlined,
                message: 'No orders yet.',
              )
            : RefreshableList(
                onRefresh: () => ref.refresh(myOrdersProvider.future),
                padding: const EdgeInsets.all(16),
                children: [
                  for (final o in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Order #${o.orderNumber}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                  ),
                                  StatusChip(o.status),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(o.itemSummary),
                              Text(
                                '${dateTime(o.createdAt)} · ${rupees(o.total)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (o.trackingLink != null)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    icon: const Icon(Icons.local_shipping),
                                    label: const Text('Track'),
                                    onPressed: () => launchUrl(
                                      Uri.parse(o.trackingLink!),
                                      mode: LaunchMode.externalApplication,
                                    ),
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
    );
  }
}
