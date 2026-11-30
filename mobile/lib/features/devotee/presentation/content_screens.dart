import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../application/devotee_providers.dart';
import '../data/devotee_repository.dart';

/// Temple directory (`pages/dashboards/devotee/components/TemplesTab.js`).
class TemplesScreen extends ConsumerStatefulWidget {
  const TemplesScreen({super.key});

  @override
  ConsumerState<TemplesScreen> createState() => _TemplesScreenState();
}

class _TemplesScreenState extends ConsumerState<TemplesScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(templesProvider(_search));
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('nav.temples', 'Temples'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: context.tr('common.search', 'Search'),
                prefixIcon: const Icon(Icons.search),
              ),
              onSubmitted: (v) => setState(() => _search = v.trim()),
            ),
          ),
          Expanded(
            child: AsyncView(
              value: value,
              onRetry: () => ref.invalidate(templesProvider(_search)),
              data: (list) => list.isEmpty
                  ? EmptyState(
                      message:
                          context.tr('common.noResults', 'No results found'),
                    )
                  : ListView(
                      children: [
                        for (final t in list)
                          ExpansionTile(
                            leading: const Icon(
                              Icons.temple_hindu,
                              color: AppColors.saffron,
                            ),
                            title: Text(t.name),
                            subtitle: Text(
                              [t.deity, t.state]
                                  .where((s) => s.isNotEmpty)
                                  .join(' · '),
                            ),
                            childrenPadding:
                                const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            children: [
                              Text(
                                t.description.isEmpty
                                    ? 'No details yet.'
                                    : t.description,
                              ),
                            ],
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

final _verseProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.watch(devoteeRepositoryProvider).randomVerse(),
);

/// Scripture library + verse of the day
/// (`components/DevoteeDashboard/ScripturesTab.js`). Section-by-section
/// reading is a follow-up (see README "Stubbed / not yet in the app").
class ScripturesScreen extends ConsumerWidget {
  const ScripturesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verse = ref.watch(_verseProvider);
    final list = ref.watch(scripturesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('scriptures.title', 'Scriptures'))),
      body: RefreshableList(
        onRefresh: () async {
          ref
            ..invalidate(_verseProvider)
            ..invalidate(scripturesProvider);
        },
        children: [
          SectionTitle(
            context.tr('scriptures.verseOfDay', 'Verse of the Day'),
            trailing: IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => ref.invalidate(_verseProvider),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AsyncView(
              value: verse,
              onRetry: () => ref.invalidate(_verseProvider),
              data: (v) {
                final d = asJson(v['data']);
                if (d.isEmpty) return const Text('No verse available.');
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          str(d['sanskrit'] ?? d['text'] ?? d['verse']),
                          style: const TextStyle(
                            fontSize: 18,
                            color: AppColors.maroon,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          str(
                            d['translation'] ??
                                d['english'] ??
                                d['meaning'],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          [
                            str(d['scripture_name'] ?? d['scripture_id']),
                            str(d['section_name']),
                            str(d['verse_num']),
                          ].where((s) => s.isNotEmpty).join(' · '),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SectionTitle(context.tr('scriptures.all', 'All Scriptures')),
          AsyncView(
            value: list,
            onRetry: () => ref.invalidate(scripturesProvider),
            data: (items) => Column(
              children: [
                for (final s in items)
                  ListTile(
                    leading: const Icon(
                      Icons.menu_book,
                      color: AppColors.saffronDark,
                    ),
                    title: Text(str(s['name'] ?? s['title'])),
                    subtitle: Text(
                      str(s['description']),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
