import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../shared/models.dart';
import '../application/devotee_providers.dart';
import '../data/devotee_repository.dart';

// Scripture library → scripture (sections) → section reader with verses,
// translations, commentaries and on-demand translation
// (`components/DevoteeDashboard/ScripturesTab.js`).

final _verseOfDayProvider = FutureProvider.autoDispose<Verse?>(
  (ref) => ref.watch(devoteeRepositoryProvider).randomVerse(),
);

final _scriptureProvider = FutureProvider.autoDispose.family<Scripture, String>(
  (ref, id) => ref.watch(devoteeRepositoryProvider).scripture(id),
);

/// Accent per scripture, like the web's gradient map.
Color scriptureColor(String id) => switch (id) {
  'bhagavad_gita' => AppColors.saffron,
  'valmiki_ramayana' => AppColors.leaf,
  'mahabharata' => AppColors.sindoor,
  'rigveda' => AppColors.goldDark,
  'atharvaveda' => AppColors.indigo,
  'yajurveda' => const Color(0xFFE0A100),
  'ramcharitmanas' => AppColors.peacock,
  _ => AppColors.maroon,
};

IconData scriptureIcon(String id) => switch (id) {
  'bhagavad_gita' => Icons.menu_book_rounded,
  'valmiki_ramayana' || 'ramcharitmanas' => Icons.auto_stories_rounded,
  'mahabharata' => Icons.shield_rounded,
  'rigveda' || 'yajurveda' => Icons.local_fire_department_rounded,
  'atharvaveda' => Icons.auto_awesome_rounded,
  _ => Icons.book_rounded,
};

String _sectionLabel(String type) => switch (type) {
  'chapter' => 'Chapters',
  'kanda' => 'Kandas',
  'mandala' => 'Mandalas',
  'book' || 'parva' => 'Books',
  _ => 'Sections',
};

// ------------------------------------------------------------- Library

class ScripturesScreen extends ConsumerStatefulWidget {
  const ScripturesScreen({super.key});

  @override
  ConsumerState<ScripturesScreen> createState() => _ScripturesScreenState();
}

class _ScripturesScreenState extends ConsumerState<ScripturesScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final verse = ref.watch(_verseOfDayProvider);
    final list = ref.watch(scripturesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('scriptures.title', 'Scriptures'))),
      body: RefreshableList(
        onRefresh: () async {
          ref
            ..invalidate(_verseOfDayProvider)
            ..invalidate(scripturesProvider);
        },
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: AsyncView(
              value: verse,
              onRetry: () => ref.invalidate(_verseOfDayProvider),
              loading: const Skeleton(height: 180, radius: AppTheme.radius),
              data: (v) => v == null
                  ? const SizedBox.shrink()
                  : _VerseOfDayCard(
                      verse: v,
                      onShuffle: () => ref.invalidate(_verseOfDayProvider),
                    ).enter(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: TextField(
              textInputAction: TextInputAction.search,
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: context.tr(
                  'scriptures.searchPlaceholder',
                  'Search scriptures...',
                ),
                prefixIcon: const Icon(Icons.search_rounded),
              ),
            ),
          ),
          SectionHeader(context.tr('scriptures.all', 'All Scriptures')),
          AsyncView(
            value: list,
            onRetry: () => ref.invalidate(scripturesProvider),
            data: (items) {
              final shown = items
                  .where(
                    (s) =>
                        _query.isEmpty ||
                        s.name.toLowerCase().contains(_query) ||
                        s.nameHindi.contains(_query),
                  )
                  .toList();
              if (items.isEmpty) {
                return const EmptyState(
                  icon: Icons.menu_book_rounded,
                  message:
                      'Scriptures haven\'t been loaded on this server '
                      'yet.',
                );
              }
              if (shown.isEmpty) {
                return EmptyState(
                  message: context.tr('common.noResults', 'No results found'),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    for (var i = 0; i < shown.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _ScriptureCard(
                          scripture: shown[i],
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ScriptureDetailScreen(initial: shown[i]),
                            ),
                          ),
                        ).enter(index: i),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _VerseOfDayCard extends StatelessWidget {
  const _VerseOfDayCard({required this.verse, required this.onShuffle});
  final Verse verse;
  final VoidCallback onShuffle;

  @override
  Widget build(BuildContext context) {
    final translation = verse.translations.isEmpty
        ? ''
        : verse.translations.values.first;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 20),
      decoration: BoxDecoration(
        gradient: AppColors.templeGradient,
        borderRadius: BorderRadius.circular(AppTheme.radius + 4),
        boxShadow: AppColors.softShadow(AppColors.maroon),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.wb_sunny_rounded,
                color: AppColors.gold,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('scriptures.verseOfDay', 'Verse of the Day'),
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Another verse',
                onPressed: onShuffle,
                icon: const Icon(Icons.shuffle_rounded, color: Colors.white70),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              verse.text,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                height: 1.55,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (translation.isNotEmpty) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                translation,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  height: 1.45,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            [
              verse.scriptureName,
              verse.sectionName,
              verse.reference,
            ].where((s) => s.isNotEmpty).join(' · '),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScriptureCard extends StatelessWidget {
  const _ScriptureCard({required this.scripture, required this.onTap});
  final Scripture scripture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = scriptureColor(scripture.id);
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IconBubble(icon: scriptureIcon(scripture.id), color: color, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  scripture.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (scripture.nameHindi.isNotEmpty)
                  Text(
                    scripture.nameHindi,
                    style: TextStyle(color: color, fontWeight: FontWeight.w600),
                  ),
                if (scripture.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    scripture.description,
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
                  children: [
                    if (scripture.category.isNotEmpty)
                      Pill(
                        label: scripture.category == 'veda'
                            ? 'Veda'
                            : 'Itihasa',
                        color: color,
                      ),
                    if (scripture.totalVerses > 0)
                      Pill(
                        label: '${scripture.totalVerses} verses',
                        color: AppColors.indigo,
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

// -------------------------------------------------------------- Detail

/// One scripture: header, its sections, and search inside it.
class ScriptureDetailScreen extends ConsumerStatefulWidget {
  const ScriptureDetailScreen({super.key, required this.initial});
  final Scripture initial;

  @override
  ConsumerState<ScriptureDetailScreen> createState() =>
      _ScriptureDetailScreenState();
}

class _ScriptureDetailScreenState extends ConsumerState<ScriptureDetailScreen> {
  final _search = TextEditingController();
  Future<List<Verse>>? _results;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _runSearch(String q) {
    q = q.trim();
    setState(() {
      _results = q.length < 2
          ? null
          : ref
                .read(devoteeRepositoryProvider)
                .searchScripture(widget.initial.id, q);
    });
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(_scriptureProvider(widget.initial.id));
    final s = value.value ?? widget.initial;
    final color = scriptureColor(s.id);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 220,
            backgroundColor: color,
            foregroundColor: Colors.white,
            systemOverlayStyle: SystemUiOverlayStyle.light,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(56, 0, 56, 16),
              centerTitle: true,
              title: Text(
                s.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              background: _ScriptureHero(scripture: s, color: color),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            sliver: SliverList.list(
              children: [
                if (s.description.isNotEmpty)
                  Text(
                    s.description,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: _runSearch,
                  decoration: InputDecoration(
                    hintText: 'Search in ${s.name}',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _results == null
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _search.clear();
                              _runSearch('');
                            },
                          ),
                  ),
                ),
                if (_results != null)
                  _SearchResults(future: _results!, color: color)
                else
                  AsyncView(
                    value: value,
                    onRetry: () =>
                        ref.invalidate(_scriptureProvider(widget.initial.id)),
                    data: (full) => _SectionList(scripture: full, color: color),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScriptureHero extends StatelessWidget {
  const _ScriptureHero({required this.scripture, required this.color});
  final Scripture scripture;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final dark = HSLColor.fromColor(color)
        .withLightness((HSLColor.fromColor(color).lightness - 0.18).clamp(0, 1))
        .toColor();
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, dark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            bottom: -20,
            child: Icon(
              scriptureIcon(scripture.id),
              size: 180,
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          if (scripture.nameHindi.isNotEmpty)
            Align(
              alignment: const Alignment(0, 0.1),
              child: Text(
                scripture.nameHindi,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionList extends StatelessWidget {
  const _SectionList({required this.scripture, required this.color});
  final Scripture scripture;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sections = scripture.sections;
    if (sections.isEmpty) {
      return const EmptyState(message: 'No sections available yet.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
          child: Text(
            '${_sectionLabel(sections.first.type)} (${sections.length})',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        for (var i = 0; i < sections.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SectionReaderScreen(
                    scripture: scripture,
                    section: sections[i],
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${sections[i].number}',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sections[i].name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (sections[i].nameHindi.isNotEmpty)
                          Text(
                            sections[i].nameHindi,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (sections[i].verseCount > 0)
                    Text(
                      '${sections[i].verseCount} verses',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ).enter(index: i),
          ),
      ],
    );
  }
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({required this.future, required this.color});
  final Future<List<Verse>> future;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Verse>>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(top: 16),
            child: SkeletonList(count: 2, itemHeight: 120),
          );
        }
        if (snap.hasError) {
          return ErrorState(message: ApiException.messageOf(snap.error!));
        }
        final list = snap.data ?? const <Verse>[];
        if (list.isEmpty) {
          return EmptyState(
            message: context.tr('common.noResults', 'No results found'),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
              child: Text(
                '${list.length} matching verses',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final v in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: VerseCard(verse: v, color: color, showSection: true),
              ),
          ],
        );
      },
    );
  }
}

// -------------------------------------------------------------- Reader

/// Verses of one section, loaded 30 at a time as you scroll.
class SectionReaderScreen extends ConsumerStatefulWidget {
  const SectionReaderScreen({
    super.key,
    required this.scripture,
    required this.section,
  });
  final Scripture scripture;
  final ScriptureSection section;

  @override
  ConsumerState<SectionReaderScreen> createState() =>
      _SectionReaderScreenState();
}

class _SectionReaderScreenState extends ConsumerState<SectionReaderScreen> {
  final _verses = <Verse>[];
  final _scroll = ScrollController();
  bool _loading = false;
  bool _hasMore = true;
  int _total = 0;
  Object? _error;
  double _fontSize = 19;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) _loadMore();
    });
    _loadMore();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(devoteeRepositoryProvider)
          .scriptureSection(
            widget.scripture.id,
            widget.section.number,
            skip: _verses.length,
          );
      if (!mounted) return;
      setState(() {
        _verses.addAll(page.verses);
        _total = page.total;
        _hasMore = page.hasMore && page.verses.isNotEmpty;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = scriptureColor(widget.scripture.id);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            Text(
              widget.section.name,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            Text(
              widget.scripture.name,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Smaller text',
            onPressed: _fontSize <= 15
                ? null
                : () => setState(() => _fontSize -= 2),
            icon: const Icon(Icons.text_decrease_rounded),
          ),
          IconButton(
            tooltip: 'Larger text',
            onPressed: _fontSize >= 29
                ? null
                : () => setState(() => _fontSize += 2),
            icon: const Icon(Icons.text_increase_rounded),
          ),
        ],
      ),
      body: _verses.isEmpty && _error != null
          ? ErrorState(
              message: ApiException.messageOf(_error!),
              onRetry: _loadMore,
            )
          : _verses.isEmpty && _loading
          ? const SkeletonList(count: 4, itemHeight: 140)
          : _verses.isEmpty
          ? const EmptyState(message: 'No verses in this section yet.')
          : ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              itemCount: _verses.length + 2,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12, left: 4),
                    child: Text(
                      '$_total verses',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  );
                }
                if (i == _verses.length + 1) {
                  if (_error != null) {
                    return TextButton(
                      onPressed: _loadMore,
                      child: const Text('Couldn\'t load more. Retry'),
                    );
                  }
                  return _hasMore
                      ? const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      : Padding(
                          padding: const EdgeInsets.all(20),
                          child: Center(
                            child: Text(
                              '॥ ${widget.section.name} ॥',
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: VerseCard(
                    verse: _verses[i - 1],
                    color: color,
                    fontSize: _fontSize,
                  ),
                );
              },
            ),
    );
  }
}

// ---------------------------------------------------------- Verse card

const _translateLanguages = {
  'en': 'English',
  'hi': 'हिन्दी',
  'ta': 'தமிழ்',
  'te': 'తెలుగు',
  'kn': 'ಕನ್ನಡ',
  'ml': 'മലയാളം',
  'mr': 'मराठी',
  'bn': 'বাংলা',
};

/// One verse: original text, then expandable translations and
/// commentaries, copy, and translate-on-demand.
class VerseCard extends ConsumerStatefulWidget {
  const VerseCard({
    super.key,
    required this.verse,
    required this.color,
    this.fontSize = 19,
    this.showSection = false,
  });
  final Verse verse;
  final Color color;
  final double fontSize;
  final bool showSection;

  @override
  ConsumerState<VerseCard> createState() => _VerseCardState();
}

class _VerseCardState extends ConsumerState<VerseCard> {
  String? _translated;
  bool _translating = false;

  Future<void> _translate() async {
    final lang = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Translate into',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  for (final e in _translateLanguages.entries)
                    Pressable(
                      onTap: () => Navigator.pop(ctx, e.key),
                      child: Container(
                        width: 104,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: widget.color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          e.value,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: widget.color,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (lang == null || !mounted) return;
    setState(() => _translating = true);
    try {
      final t = await ref
          .read(devoteeRepositoryProvider)
          .translate(widget.verse.text, lang);
      if (mounted) {
        setState(
          () => _translated = t.isEmpty ? 'Translation not available.' : t,
        );
      }
    } catch (e) {
      if (mounted) showSnack(context, ApiException.messageOf(e), error: true);
    } finally {
      if (mounted) setState(() => _translating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.verse;
    final ref0 = v.reference;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (ref0.isNotEmpty || widget.showSection)
                Expanded(
                  child: Text(
                    [
                      if (widget.showSection) v.sectionName,
                      ref0,
                    ].where((s) => s.isNotEmpty).join(' · '),
                    style: TextStyle(
                      color: widget.color,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                )
              else
                const Spacer(),
              IconButton(
                tooltip: 'Copy verse',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.copy_rounded, size: 18),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: v.text));
                  showSnack(context, 'Verse copied');
                },
              ),
              IconButton(
                tooltip: 'Translate',
                visualDensity: VisualDensity.compact,
                icon: _translating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.translate_rounded, size: 18),
                onPressed: _translating ? null : _translate,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SelectableText(
              v.text,
              style: TextStyle(
                fontSize: widget.fontSize,
                height: 1.6,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (_translated != null)
            Container(
              margin: const EdgeInsets.only(top: 10, right: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(_translated!, style: const TextStyle(height: 1.5)),
            ),
          if (v.translations.isNotEmpty)
            _Expandable(
              title: 'Translations (${v.translations.length})',
              icon: Icons.g_translate_rounded,
              color: widget.color,
              entries: v.translations,
            ),
          if (v.commentaries.isNotEmpty)
            _Expandable(
              title: 'Commentaries (${v.commentaries.length})',
              icon: Icons.forum_rounded,
              color: widget.color,
              entries: v.commentaries,
            ),
        ],
      ),
    );
  }
}

class _Expandable extends StatelessWidget {
  const _Expandable({
    required this.title,
    required this.icon,
    required this.color,
    required this.entries,
  });
  final String title;
  final IconData icon;
  final Color color;
  final Map<String, String> entries;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          tilePadding: const EdgeInsets.only(right: 8),
          childrenPadding: const EdgeInsets.only(right: 8, bottom: 4),
          dense: true,
          leading: Icon(icon, size: 18, color: color),
          title: Text(
            title,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
          children: [
            for (final e in entries.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.key,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(e.value, style: const TextStyle(height: 1.5)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
