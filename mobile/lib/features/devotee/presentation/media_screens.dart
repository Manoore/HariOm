import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/temple_loader.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../shared/content_models.dart';
import '../data/content_repository.dart';

/// Opens a YouTube (or any) link in an in-app browser sheet, falling back
/// to the external app.
Future<void> openWatchLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || url.isEmpty) {
    showSnack(context, 'This video link isn’t available yet', error: true);
    return;
  }
  final ok =
      await launchUrl(uri, mode: LaunchMode.inAppBrowserView) ||
      await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    showSnack(context, 'Couldn’t open the video', error: true);
  }
}

// ================================================================ Live

final liveStreamsProvider = FutureProvider.autoDispose<List<LiveStream>>(
  (ref) => ref.watch(contentRepositoryProvider).liveStreams(),
);

final _remindersProvider = FutureProvider.autoDispose<Set<String>>(
  (ref) => ref.watch(contentRepositoryProvider).reminders(),
);

/// Live darshan: aartis and pujas streamed by priests, live now and
/// coming up, with reminders.
class LiveDarshanScreen extends ConsumerWidget {
  const LiveDarshanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streams = ref.watch(liveStreamsProvider);
    final reminders = ref.watch(_remindersProvider).value ?? const {};
    return Scaffold(
      appBar: AppBar(title: const Text('Live Darshan')),
      body: AsyncView(
        value: streams,
        loading: const SkeletonList(count: 3, itemHeight: 230),
        onRetry: () => ref.invalidate(liveStreamsProvider),
        data: (list) {
          final live = list.where((s) => s.isLive).toList();
          final upcoming = list.where((s) => !s.isLive).toList();
          return RefreshIndicator(
            color: AppColors.saffron,
            onRefresh: () async {
              ref
                ..invalidate(_remindersProvider)
                ..invalidate(liveStreamsProvider);
              await ref.read(liveStreamsProvider.future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                const _LiveHero().enter(),
                if (list.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: EmptyState(
                      icon: Icons.videocam_off_rounded,
                      message:
                          'No darshan scheduled right now.\nPull down to '
                          'refresh, or explore the Bhakti library meanwhile.',
                    ),
                  ),
                if (live.isNotEmpty) ...[
                  const SectionHeader('Live now'),
                  for (var i = 0; i < live.length; i++)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: _StreamCard(stream: live[i]).enter(index: i),
                    ),
                ],
                if (upcoming.isNotEmpty) ...[
                  const SectionHeader('Coming up'),
                  for (var i = 0; i < upcoming.length; i++)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: _StreamCard(
                        stream: upcoming[i],
                        reminded: reminders.contains(upcoming[i].id),
                      ).enter(index: i),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LiveHero extends StatelessWidget {
  const _LiveHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.templeGradient,
        borderRadius: BorderRadius.circular(26),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Darshan from anywhere',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Join aartis and pujas live, or set a reminder and we’ll '
                  'notify you when they begin.',
                  style: TextStyle(color: Colors.white70, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const Diya(size: 56),
        ],
      ),
    );
  }
}

class _StreamCard extends ConsumerStatefulWidget {
  const _StreamCard({required this.stream, this.reminded = false});
  final LiveStream stream;
  final bool reminded;

  @override
  ConsumerState<_StreamCard> createState() => _StreamCardState();
}

class _StreamCardState extends ConsumerState<_StreamCard> {
  late bool _reminded = widget.reminded;

  @override
  void didUpdateWidget(_StreamCard old) {
    super.didUpdateWidget(old);
    if (old.reminded != widget.reminded) _reminded = widget.reminded;
  }

  Future<void> _toggleReminder() async {
    final repo = ref.read(contentRepositoryProvider);
    final next = !_reminded;
    setState(() => _reminded = next);
    final ok = await runWithFeedback(
      context,
      () => next
          ? repo.remind(widget.stream.id)
          : repo.unremind(widget.stream.id),
      success: next ? 'We’ll notify you when it starts 🔔' : 'Reminder removed',
    );
    if (!ok && mounted) setState(() => _reminded = !next);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.stream;
    return SoftCard(
      padding: EdgeInsets.zero,
      onTap: s.isLive ? () => openWatchLink(context, s.youtubeUrl) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (s.thumbnail != null)
                  AppImage(
                    url: s.thumbnail,
                    fallback: const TempleThumb(
                      icon: Icons.temple_hindu_rounded,
                    ),
                  )
                else
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: AppColors.templeGradient,
                    ),
                    child: Center(
                      child: Icon(
                        Icons.temple_hindu_rounded,
                        size: 64,
                        color: AppColors.gold,
                      ),
                    ),
                  ),
                Positioned(
                  left: 12,
                  top: 12,
                  child: s.isLive
                      ? const _LiveBadge()
                      : Glass(
                          radius: 20,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            child: Text(
                              s.scheduledAt == null
                                  ? 'Scheduled'
                                  : dateTime(s.scheduledAt),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                ),
                if (s.isLive)
                  const Center(
                    child: CircleAvatar(
                      radius: 28,
                      backgroundColor: Colors.white,
                      child: Icon(
                        Icons.play_arrow_rounded,
                        size: 36,
                        color: AppColors.sindoor,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (s.priestName.isNotEmpty) s.priestName,
                          if (s.isLive && s.viewers > 0)
                            '${s.viewers} watching',
                        ].join(' · '),
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                if (s.isLive)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.sindoor,
                    ),
                    onPressed: () => openWatchLink(context, s.youtubeUrl),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Watch'),
                  )
                else
                  IconButton.filledTonal(
                    tooltip: _reminded ? 'Remove reminder' : 'Remind me',
                    onPressed: _toggleReminder,
                    icon: Icon(
                      _reminded
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_none_rounded,
                      color: _reminded ? AppColors.saffronDark : null,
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

class _LiveBadge extends StatelessWidget {
  const _LiveBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.sindoor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .fadeOut(duration: 700.ms),
          const SizedBox(width: 6),
          const Text(
            'LIVE',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 12,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================= Bhakti library

final _videoCatsProvider = FutureProvider.autoDispose<List<LibraryCategory>>(
  (ref) => ref.watch(contentRepositoryProvider).videoCategories(),
);
final _videosProvider =
    FutureProvider.autoDispose<Map<String, List<BhaktiVideo>>>(
      (ref) => ref.watch(contentRepositoryProvider).videos(),
    );
final _chantsProvider =
    FutureProvider.autoDispose<Map<String, List<AudioChant>>>(
      (ref) => ref.watch(contentRepositoryProvider).chants(),
    );

/// Bhakti library: devotional videos (aartis, bhajans, chalisas…) and
/// chants you can listen to in the app.
class BhaktiLibraryScreen extends StatefulWidget {
  const BhaktiLibraryScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<BhaktiLibraryScreen> createState() => _BhaktiLibraryScreenState();
}

class _BhaktiLibraryScreenState extends State<BhaktiLibraryScreen> {
  final _player = ChantPlayer();

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Bhakti Library'),
          bottom: const TabBar(
            indicatorColor: AppColors.saffron,
            labelColor: AppColors.saffronDark,
            unselectedLabelColor: AppColors.textSecondary,
            labelStyle: TextStyle(fontWeight: FontWeight.w800),
            tabs: [
              Tab(icon: Icon(Icons.ondemand_video_rounded), text: 'Videos'),
              Tab(icon: Icon(Icons.graphic_eq_rounded), text: 'Chants'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            const _VideosTab(),
            _ChantsTab(player: _player),
          ],
        ),
        bottomNavigationBar: ListenableBuilder(
          listenable: _player,
          builder: (_, _) => _player.current == null
              ? const SizedBox.shrink()
              : _MiniPlayer(player: _player),
        ),
      ),
    );
  }
}

class _VideosTab extends ConsumerStatefulWidget {
  const _VideosTab();

  @override
  ConsumerState<_VideosTab> createState() => _VideosTabState();
}

class _VideosTabState extends ConsumerState<_VideosTab>
    with AutomaticKeepAliveClientMixin {
  String? _cat;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cats = ref.watch(_videoCatsProvider).value ?? const [];
    final videos = ref.watch(_videosProvider);
    return AsyncView(
      value: videos,
      onRetry: () => ref.invalidate(_videosProvider),
      data: (byCat) {
        final keys = cats.isEmpty
            ? byCat.keys.toList()
            : [for (final c in cats) c.key];
        final label = {for (final c in cats) c.key: c.label};
        final shown = _cat == null
            ? [for (final k in keys) ...?byCat[k]]
            : byCat[_cat] ?? const <BhaktiVideo>[];
        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: 58,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
                  children: [
                    _Chip(
                      'All',
                      _cat == null,
                      () => setState(() => _cat = null),
                    ),
                    for (final k in keys)
                      _Chip(
                        label[k] ?? titleCase(k.replaceAll('_', ' ')),
                        _cat == k,
                        () => setState(() => _cat = k),
                      ),
                  ],
                ),
              ),
            ),
            if (shown.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.ondemand_video_rounded,
                  message: 'No videos in this collection yet.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                sliver: SliverList.separated(
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (_, i) =>
                      _VideoCard(video: shown[i]).enter(index: i),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, this.selected, this.onTap);
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            gradient: selected ? AppColors.saffronGradient : null,
            color: selected ? null : Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: AppColors.softShadow(),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _VideoCard extends StatelessWidget {
  const _VideoCard({required this.video});
  final BhaktiVideo video;

  @override
  Widget build(BuildContext context) {
    final v = video;
    return SoftCard(
      padding: EdgeInsets.zero,
      onTap: () => openWatchLink(context, v.watchUrl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppImage(
                  url: v.thumb,
                  fallback: TempleThumb(label: v.category),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0x99000000)],
                      stops: [0.55, 1],
                    ),
                  ),
                ),
                const Center(
                  child: CircleAvatar(
                    radius: 26,
                    backgroundColor: Color(0xE6FFFFFF),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      size: 34,
                      color: AppColors.saffronDark,
                    ),
                  ),
                ),
                if (v.duration.isNotEmpty)
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        v.duration,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  v.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    height: 1.3,
                  ),
                ),
                if (v.artist.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    v.artist,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- chants

/// Wraps just_audio for the chants tab: resolves the recording, then plays.
class ChantPlayer extends ChangeNotifier {
  ChantPlayer() {
    _subs = [
      _audio.playerStateStream.listen((_) => notifyListeners()),
      _audio.positionStream.listen((_) => notifyListeners()),
    ];
  }

  final _audio = AudioPlayer();
  late final List<StreamSubscription<Object?>> _subs;

  AudioChant? current;
  bool resolving = false;
  String? error;

  bool get playing => _audio.playing;
  bool get buffering =>
      resolving ||
      _audio.processingState == ProcessingState.loading ||
      _audio.processingState == ProcessingState.buffering;
  Duration get position => _audio.position;
  Duration get duration => _audio.duration ?? Duration.zero;

  Future<void> play(ContentRepository repo, AudioChant chant) async {
    if (current?.id == chant.id) return toggle();
    current = chant;
    resolving = true;
    error = null;
    notifyListeners();
    try {
      await _audio.stop();
      final url = await repo.chantUrl(chant.id);
      if (current?.id != chant.id) return;
      await _audio.setUrl(url);
      resolving = false;
      notifyListeners();
      unawaited(_audio.play());
    } catch (e) {
      resolving = false;
      error = 'This recording isn’t available right now.';
      notifyListeners();
    }
  }

  Future<void> toggle() async {
    if (_audio.playing) {
      await _audio.pause();
    } else {
      if (_audio.processingState == ProcessingState.completed) {
        await _audio.seek(Duration.zero);
      }
      unawaited(_audio.play());
    }
  }

  Future<void> seek(Duration d) => _audio.seek(d);

  Future<void> close() async {
    await _audio.stop();
    current = null;
    error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _audio.dispose();
    super.dispose();
  }
}

class _ChantsTab extends ConsumerStatefulWidget {
  const _ChantsTab({required this.player});
  final ChantPlayer player;

  @override
  ConsumerState<_ChantsTab> createState() => _ChantsTabState();
}

class _ChantsTabState extends ConsumerState<_ChantsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const _palette = [
    AppColors.saffron,
    AppColors.indigo,
    AppColors.peacock,
    AppColors.lotus,
    AppColors.goldDark,
    AppColors.leaf,
    AppColors.sindoor,
  ];

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final chants = ref.watch(_chantsProvider);
    return AsyncView(
      value: chants,
      onRetry: () => ref.invalidate(_chantsProvider),
      data: (byCat) => byCat.isEmpty
          ? const EmptyState(
              icon: Icons.graphic_eq_rounded,
              message: 'The chant library is empty.',
            )
          : ListenableBuilder(
              listenable: widget.player,
              builder: (context, _) => ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  for (final (ci, e) in byCat.entries.indexed) ...[
                    SectionHeader(titleCase(e.key.toLowerCase())),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SoftCard(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          children: [
                            for (final (i, c) in e.value.indexed) ...[
                              if (i > 0)
                                const Divider(
                                  height: 1,
                                  indent: 70,
                                  color: AppColors.border,
                                ),
                              _ChantRow(
                                chant: c,
                                color: _palette[ci % _palette.length],
                                player: widget.player,
                              ),
                            ],
                          ],
                        ),
                      ).enter(index: ci),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _ChantRow extends ConsumerWidget {
  const _ChantRow({
    required this.chant,
    required this.color,
    required this.player,
  });
  final AudioChant chant;
  final Color color;
  final ChantPlayer player;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCurrent = player.current?.id == chant.id;
    final playing = isCurrent && player.playing && !player.buffering;
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        onTap: () => player.play(ref.read(contentRepositoryProvider), chant),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withValues(alpha: isCurrent ? 1 : 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: isCurrent && player.buffering
              ? Padding(
                  padding: const EdgeInsets.all(11),
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: isCurrent ? Colors.white : color,
                  ),
                )
              : Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: isCurrent ? Colors.white : color,
                ),
        ),
        title: Text(
          chant.title,
          style: TextStyle(
            fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
            color: isCurrent ? AppColors.saffronDark : AppColors.textPrimary,
          ),
        ),
        trailing: playing
            ? const Icon(Icons.graphic_eq_rounded, color: AppColors.saffron)
            : null,
      ),
    );
  }
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({required this.player});
  final ChantPlayer player;

  String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = player.current!;
    final total = player.duration.inMilliseconds;
    final pos = player.position.inMilliseconds.clamp(0, total == 0 ? 1 : total);
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.templeGradient),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Diya(size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          player.error ??
                              (player.buffering
                                  ? 'Finding the recording…'
                                  : '${_fmt(player.position)} / '
                                        '${_fmt(player.duration)}'),
                          style: TextStyle(
                            color: player.error != null
                                ? AppColors.gold
                                : Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    color: Colors.white,
                    iconSize: 34,
                    onPressed: player.error != null || player.buffering
                        ? null
                        : player.toggle,
                    icon: Icon(
                      player.playing
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_fill_rounded,
                    ),
                  ),
                  IconButton(
                    color: Colors.white70,
                    tooltip: 'Close',
                    onPressed: player.close,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              if (total > 0)
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                    overlayShape: SliderComponentShape.noOverlay,
                    activeTrackColor: AppColors.gold,
                    inactiveTrackColor: Colors.white24,
                    thumbColor: AppColors.gold,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 6, 12, 4),
                    child: Slider(
                      value: pos / total,
                      onChanged: (v) => player.seek(
                        Duration(milliseconds: (v * total).round()),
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


/// Stand-in for a missing video thumbnail: a maroon temple card with a
/// faint ॐ, so a dead YouTube image still looks intentional.
class TempleThumb extends StatelessWidget {
  const TempleThumb({super.key, this.label = '', this.icon});
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.templeGradient),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -10,
            top: -30,
            child: Text(
              'ॐ',
              style: TextStyle(
                fontSize: 170,
                height: 1,
                color: AppColors.gold.withValues(alpha: 0.16),
              ),
            ),
          ),
          if (icon != null)
            Center(
              child: Icon(
                icon,
                size: 56,
                color: AppColors.gold.withValues(alpha: 0.9),
              ),
            ),
          if (label.isNotEmpty)
            Positioned(
              left: 14,
              top: 12,
              child: Text(
                label.toUpperCase(),
                style: const TextStyle(
                  color: AppColors.gold,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
