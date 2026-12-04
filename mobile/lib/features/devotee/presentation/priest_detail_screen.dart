import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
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

    if (!value.hasValue) {
      return Scaffold(
        appBar: AppBar(title: Text(initial?.name ?? 'Priest')),
        body: AsyncView(
          value: value,
          onRetry: () => ref.invalidate(_priestProvider(priestId)),
          data: (_) => const SizedBox.shrink(),
        ),
      );
    }

    final p = value.requireValue;
    // The detail endpoint may omit services; fall back to the list's.
    final services = p.services.isNotEmpty
        ? p.services
        : (initial?.services ?? const <PriestService>[]);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          _ProfileHeader(priest: p),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: _StatsCard(priest: p).enter(),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverList.list(
              children: [
                if (p.isVerified || p.location.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      if (p.isVerified)
                        const Pill(
                          label: 'Verified priest',
                          icon: Icons.verified_rounded,
                          color: AppColors.success,
                        ),
                      if (p.location.isNotEmpty)
                        Pill(
                          label: p.location,
                          icon: Icons.place_rounded,
                          color: AppColors.peacock,
                        ),
                    ],
                  ),
                if (p.bio.isNotEmpty) ...[
                  const _Heading('About'),
                  Text(
                    p.bio,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (p.specializations.isNotEmpty) ...[
                  const _Heading('Specialises in'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in p.specializations)
                        Pill(label: s, color: AppColors.saffronDark),
                    ],
                  ),
                ],
                if (p.languages.isNotEmpty) ...[
                  const _Heading('Languages'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final l in p.languages)
                        Pill(
                          label: l,
                          icon: Icons.translate_rounded,
                          color: AppColors.indigo,
                        ),
                    ],
                  ),
                ],
                _Heading('Services (${services.length})'),
                if (services.isEmpty)
                  const EmptyState(message: 'No services listed yet.'),
                for (var i = 0; i < services.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _ServiceCard(
                      service: services[i],
                      onBook: () => context.push(
                        '/devotee/book',
                        extra: BookingArgs(priest: p, service: services[i]),
                      ),
                    ).enter(index: i + 1),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.priest});
  final Priest priest;

  @override
  Widget build(BuildContext context) {
    final photo = priest.photo;
    return SliverAppBar(
      pinned: true,
      stretch: true,
      expandedHeight: 270,
      backgroundColor: AppColors.maroon,
      foregroundColor: Colors.white,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: true,
        expandedTitleScale: 1.35,
        titlePadding: const EdgeInsets.fromLTRB(56, 0, 56, 16),
        title: Text(
          priest.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        stretchModes: const [StretchMode.zoomBackground],
        background: DecoratedBox(
          decoration: const BoxDecoration(gradient: AppColors.templeGradient),
          child: Stack(
            children: [
              Positioned(
                right: -30,
                top: 20,
                child: Text(
                  'ॐ',
                  style: TextStyle(
                    fontSize: 200,
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                ),
              ),
              Align(
                alignment: const Alignment(0, -0.05),
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.goldGradient,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.gold.withValues(alpha: 0.45),
                        blurRadius: 24,
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 50,
                    backgroundColor: AppColors.saffronLight,
                    backgroundImage: photo != null && photo.startsWith('http')
                        ? CachedNetworkImageProvider(photo)
                        : null,
                    child: photo != null && photo.startsWith('http')
                        ? null
                        : Text(
                            priest.name.trim().isEmpty
                                ? '?'
                                : priest.name.trim()[0].toUpperCase(),
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.priest});
  final Priest priest;

  @override
  Widget build(BuildContext context) {
    Widget stat(IconData icon, Color color, String value, String label) =>
        Expanded(
          child: Column(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        );
    Widget divider() =>
        Container(width: 1, height: 40, color: AppColors.border);

    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Row(
        children: [
          stat(
            Icons.star_rounded,
            AppColors.goldDark,
            priest.rating > 0 ? priest.rating.toStringAsFixed(1) : '–',
            'Rating',
          ),
          divider(),
          stat(
            Icons.reviews_rounded,
            AppColors.lotus,
            '${priest.totalReviews}',
            'Reviews',
          ),
          divider(),
          stat(
            Icons.workspace_premium_rounded,
            AppColors.indigo,
            '${priest.experienceYears} yrs',
            'Experience',
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, required this.onBook});
  final PriestService service;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final s = service;
    final homeVisit =
        s.locationType == 'home_visit' || s.locationType == 'offline';
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconBubble(
                icon: Icons.local_fire_department_rounded,
                color: AppColors.saffron,
                size: 46,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (s.duration.isNotEmpty)
                          Pill(
                            label: s.duration,
                            icon: Icons.schedule_rounded,
                            color: AppColors.indigo,
                          ),
                        Pill(
                          label: homeVisit ? 'Home visit' : 'Online',
                          icon: homeVisit
                              ? Icons.home_rounded
                              : Icons.videocam_rounded,
                          color: AppColors.peacock,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (s.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              s.description,
              style: const TextStyle(
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ],
          if (s.samagri.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.spa_rounded, size: 15, color: AppColors.leaf),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Samagri: ${s.samagri.join(', ')}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  rupees(s.price),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.saffronDark,
                  ),
                ),
              ),
              SizedBox(
                width: 130,
                child: GradientButton(
                  label: 'Book',
                  icon: Icons.event_available_rounded,
                  height: 46,
                  onPressed: onBook,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
