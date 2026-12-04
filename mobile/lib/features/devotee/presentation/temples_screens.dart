import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../shared/models.dart';
import '../data/devotee_repository.dart';

// Temple directory with state/deity filters and full temple pages
// (`pages/dashboards/devotee/components/TemplesTab.js`).

typedef _TempleQuery = ({String search, String? state, String? deity});

final _templesProvider = FutureProvider.autoDispose
    .family<List<Temple>, _TempleQuery>(
      (ref, q) => ref
          .watch(devoteeRepositoryProvider)
          .temples(search: q.search, state: q.state, deity: q.deity),
    );

final _templeStatsProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.watch(devoteeRepositoryProvider).templeStats(),
);

final _templeStatesProvider = FutureProvider.autoDispose<List<NamedCount>>(
  (ref) => ref.watch(devoteeRepositoryProvider).templeStates(),
);

final _templeDeitiesProvider = FutureProvider.autoDispose<List<NamedCount>>(
  (ref) => ref.watch(devoteeRepositoryProvider).templeDeities(),
);

final _templeProvider = FutureProvider.autoDispose.family<Temple, String>(
  (ref, id) => ref.watch(devoteeRepositoryProvider).temple(id),
);

// ------------------------------------------------------------ Directory

class TemplesScreen extends ConsumerStatefulWidget {
  const TemplesScreen({super.key});

  @override
  ConsumerState<TemplesScreen> createState() => _TemplesScreenState();
}

class _TemplesScreenState extends ConsumerState<TemplesScreen> {
  String _search = '';
  String? _state;
  String? _deity;

  _TempleQuery get _query => (search: _search, state: _state, deity: _deity);

  Future<void> _pick({
    required String title,
    required List<NamedCount> options,
    required String? current,
    required ValueChanged<String?> onPicked,
  }) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            ListTile(
              leading: Icon(
                current == null
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: AppColors.saffron,
              ),
              title: const Text('All'),
              onTap: () => Navigator.pop(ctx, ''),
            ),
            for (final o in options)
              ListTile(
                leading: Icon(
                  current == o.name
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: AppColors.saffron,
                ),
                title: Text(o.name),
                trailing: Text(
                  '${o.count}',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                onTap: () => Navigator.pop(ctx, o.name),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    onPicked(picked.isEmpty ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    final temples = ref.watch(_templesProvider(_query));
    final stats = ref.watch(_templeStatsProvider).value;
    final states = ref.watch(_templeStatesProvider).value ?? const [];
    final deities = ref.watch(_templeDeitiesProvider).value ?? const [];

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('nav.temples', 'Temples'))),
      body: RefreshableList(
        onRefresh: () async {
          ref
            ..invalidate(_templesProvider(_query))
            ..invalidate(_templeStatsProvider);
        },
        children: [
          if (stats != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _StatsHero(stats: stats).enter(),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: TextField(
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search temples by name',
                prefixIcon: const Icon(Icons.search_rounded),
              ),
              onSubmitted: (v) => setState(() => _search = v.trim()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: _FilterButton(
                    icon: Icons.map_rounded,
                    label: _state ?? 'All states',
                    active: _state != null,
                    onTap: states.isEmpty
                        ? null
                        : () => _pick(
                            title: 'State',
                            options: states,
                            current: _state,
                            onPicked: (v) => setState(() => _state = v),
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _FilterButton(
                    icon: Icons.self_improvement_rounded,
                    label: _deity ?? 'All deities',
                    active: _deity != null,
                    onTap: deities.isEmpty
                        ? null
                        : () => _pick(
                            title: 'Deity',
                            options: deities,
                            current: _deity,
                            onPicked: (v) => setState(() => _deity = v),
                          ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AsyncView(
            value: temples,
            onRetry: () => ref.invalidate(_templesProvider(_query)),
            data: (list) => list.isEmpty
                ? EmptyState(
                    icon: Icons.temple_hindu_rounded,
                    message: context.tr('common.noResults', 'No results found'),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        for (var i = 0; i < list.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _TempleCard(
                              temple: list[i],
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      TempleDetailScreen(initial: list[i]),
                                ),
                              ),
                            ).enter(index: i),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _StatsHero extends StatelessWidget {
  const _StatsHero({required this.stats});
  final Json stats;

  @override
  Widget build(BuildContext context) {
    Widget stat(String value, String label) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
      decoration: BoxDecoration(
        gradient: AppColors.templeGradient,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        boxShadow: AppColors.softShadow(AppColors.maroon),
      ),
      child: Row(
        children: [
          stat('${integer(stats['total_temples'])}', 'Temples'),
          stat('${integer(stats['total_states'])}', 'States'),
          stat('${integer(stats['total_deities'])}', 'Deities'),
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = active ? Colors.white : AppColors.textPrimary;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: active ? null : Colors.white,
          gradient: active ? AppColors.saffronGradient : null,
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppColors.softShadow(),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: active ? Colors.white : AppColors.saffronDark,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: fg, fontWeight: FontWeight.w700),
              ),
            ),
            Icon(Icons.expand_more_rounded, size: 20, color: fg),
          ],
        ),
      ),
    );
  }
}

/// Deterministic accent so each temple card gets its own colour.
Color _templeColor(String seed) {
  const palette = [
    AppColors.saffron,
    AppColors.sindoor,
    AppColors.peacock,
    AppColors.indigo,
    AppColors.lotus,
    AppColors.leaf,
    AppColors.goldDark,
  ];
  return palette[seed.hashCode.abs() % palette.length];
}

class _TempleCard extends StatelessWidget {
  const _TempleCard({required this.temple, required this.onTap});
  final Temple temple;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = _templeColor(temple.name);
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: 72,
              height: 72,
              child: AppImage(
                url: temple.image,
                fallbackIcon: Icons.temple_hindu_rounded,
                fallbackColor: color,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  temple.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (temple.description.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    temple.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (temple.deity.isNotEmpty)
                      Pill(
                        label: temple.deity,
                        icon: Icons.self_improvement_rounded,
                        color: color,
                      ),
                    if (temple.state.isNotEmpty)
                      Pill(
                        label: temple.state,
                        icon: Icons.place_rounded,
                        color: AppColors.peacock,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- Detail

class TempleDetailScreen extends ConsumerWidget {
  const TempleDetailScreen({super.key, required this.initial});
  final Temple initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(_templeProvider(initial.id));
    final t = value.value ?? initial;
    final color = _templeColor(t.name);

    final sections = [
      (Icons.info_rounded, 'About', t.description, AppColors.saffron),
      (
        Icons.auto_stories_rounded,
        'Legend & history',
        t.story,
        AppColors.sindoor,
      ),
      (
        Icons.account_balance_rounded,
        'Architecture',
        t.architecture,
        AppColors.indigo,
      ),
      (
        Icons.directions_walk_rounded,
        'Visiting guide',
        t.visitingGuide,
        AppColors.peacock,
      ),
      (
        Icons.menu_book_rounded,
        'In the scriptures',
        t.mentionInScripture,
        AppColors.goldDark,
      ),
    ].where((s) => s.$3.trim().isNotEmpty).toList();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            stretch: true,
            expandedHeight: 260,
            backgroundColor: AppColors.maroon,
            foregroundColor: Colors.white,
            systemOverlayStyle: SystemUiOverlayStyle.light,
            flexibleSpace: FlexibleSpaceBar(
              centerTitle: true,
              titlePadding: const EdgeInsets.fromLTRB(56, 0, 56, 16),
              title: Text(
                t.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              stretchModes: const [StretchMode.zoomBackground],
              background: Stack(
                fit: StackFit.expand,
                children: [
                  if (t.image != null)
                    AppImage(url: t.image, fallbackColor: color)
                  else
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: AppColors.templeGradient,
                      ),
                    ),
                  // Darken the bottom so the title stays readable.
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xAA2A0610)],
                        stops: [0.45, 1],
                      ),
                    ),
                  ),
                  if (t.image == null)
                    // Fade the emblem out as the header collapses so it
                    // never sits under the shrinking title.
                    Builder(
                      builder: (context) {
                        final bar = context
                            .dependOnInheritedWidgetOfExactType<
                              FlexibleSpaceBarSettings
                            >();
                        var progress = 1.0;
                        if (bar != null && bar.maxExtent > bar.minExtent) {
                          progress =
                              ((bar.currentExtent - bar.minExtent) /
                                      (bar.maxExtent - bar.minExtent))
                                  .clamp(0.0, 1.0);
                        }
                        final fade = ((progress - 0.45) / 0.55).clamp(0.0, 1.0);
                        return Align(
                          alignment: const Alignment(0, -0.15),
                          child: Opacity(
                            opacity: fade,
                            child: Icon(
                              Icons.temple_hindu_rounded,
                              size: 96,
                              color: AppColors.gold.withValues(alpha: 0.85),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            sliver: SliverList.list(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    if (t.deity.isNotEmpty)
                      Pill(
                        label: t.deity,
                        icon: Icons.self_improvement_rounded,
                        color: color,
                      ),
                    if (t.state.isNotEmpty)
                      Pill(
                        label: [
                          t.city,
                          t.state,
                        ].where((s) => s.isNotEmpty).join(', '),
                        icon: Icons.place_rounded,
                        color: AppColors.peacock,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (value.isLoading && !t.hasDetails)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: SkeletonList(count: 2, itemHeight: 120),
                  )
                else if (sections.isEmpty)
                  const EmptyState(
                    icon: Icons.temple_hindu_rounded,
                    message: 'Details for this temple are coming soon.',
                  )
                else
                  for (var i = 0; i < sections.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: _InfoSection(
                        icon: sections[i].$1,
                        title: sections[i].$2,
                        body: sections[i].$3,
                        color: sections[i].$4,
                        initiallyExpanded: i < 2,
                      ).enter(index: i),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({
    required this.icon,
    required this.title,
    required this.body,
    required this.color,
    this.initiallyExpanded = false,
  });
  final IconData icon;
  final String title;
  final String body;
  final Color color;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: Material(
          type: MaterialType.transparency,
          child: ExpansionTile(
            initiallyExpanded: initiallyExpanded,
            shape: const RoundedRectangleBorder(),
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 4,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            leading: IconBubble(icon: icon, color: color, size: 38),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                body.trim(),
                style: const TextStyle(
                  height: 1.6,
                  fontSize: 15,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
