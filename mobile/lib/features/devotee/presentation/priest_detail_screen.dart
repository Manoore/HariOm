import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models.dart';
import '../data/devotee_repository.dart';
import 'booking_screen.dart';

final _priestProvider = FutureProvider.autoDispose.family<Priest, String>(
  (ref, id) => ref.watch(devoteeRepositoryProvider).priest(id),
);

/// Priest profile with bookable services
/// (`components/DevoteeDashboard/PriestDetailView.js`).
class PriestDetailScreen extends ConsumerWidget {
  const PriestDetailScreen({super.key, required this.priestId, this.initial});
  final String priestId;
  final Priest? initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remote = ref.watch(_priestProvider(priestId));
    // Show the list item immediately; replace with the full record.
    final value = remote.hasValue || initial == null
        ? remote
        : AsyncData<Priest>(initial!);

    return Scaffold(
      appBar: AppBar(title: Text(initial?.name ?? 'Priest')),
      body: AsyncView(
        value: value,
        onRetry: () => ref.invalidate(_priestProvider(priestId)),
        data: (p) {
          // The detail endpoint may omit services; fall back to the list's.
          final services = p.services.isNotEmpty
              ? p.services
              : (initial?.services ?? const <PriestService>[]);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Avatar(name: p.name, url: p.photo, radius: 36),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        Text(
                          [
                            '${p.experienceYears} yrs experience',
                            if (p.rating > 0)
                              '★ ${p.rating.toStringAsFixed(1)} '
                                  '(${p.totalReviews})',
                          ].join(' · '),
                        ),
                        if (p.location.isNotEmpty) Text(p.location),
                      ],
                    ),
                  ),
                ],
              ),
              if (p.bio.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(p.bio),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in [...p.specializations, ...p.languages])
                    Chip(label: Text(s)),
                ],
              ),
              const SizedBox(height: 16),
              Text('Services', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              if (services.isEmpty)
                const EmptyState(message: 'No services listed yet.'),
              for (final s in services)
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
                                  s.name,
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                              Text(
                                rupees(s.price),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.saffronDark,
                                ),
                              ),
                            ],
                          ),
                          if (s.description.isNotEmpty) Text(s.description),
                          if (s.duration.isNotEmpty)
                            Text(
                              s.duration,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          if (s.samagri.isNotEmpty)
                            Text(
                              'Samagri: ${s.samagri.join(', ')}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton(
                              onPressed: () => context.push(
                                '/devotee/book',
                                extra: BookingArgs(priest: p, service: s),
                              ),
                              child: const Text('Book'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
