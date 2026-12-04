import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/json.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../shared/content_models.dart';
import '../../devotee/data/content_repository.dart';
import '../../devotee/presentation/feed_screens.dart';
import '../../devotee/presentation/media_screens.dart';

final _studioRepoProvider = Provider<_StudioRepository>(
  (ref) => _StudioRepository(ref.watch(apiClientProvider)),
);

/// Priest content routes under `/api/priest/*`.
class _StudioRepository {
  _StudioRepository(this._api);
  final ApiClient _api;

  Future<List<FeedPost>> posts() async => asJsonList(
    asJson(await _api.get('/api/priest/posts'))['posts'],
  ).map(FeedPost.fromJson).toList();
  Future<void> createPost(String content, String? imageUrl) => _api.post(
    '/api/priest/posts',
    body: {'content': content, 'image_url': ?imageUrl},
  );
  Future<void> deletePost(String id) => _api.delete('/api/priest/posts/$id');

  Future<List<LiveStream>> streams() async => asJsonList(
    asJson(await _api.get('/api/priest/streams'))['streams'],
  ).map(LiveStream.fromJson).toList();
  Future<void> createStream(Json body) =>
      _api.post('/api/priest/streams', body: body);
  Future<void> updateStream(String id, Json body) =>
      _api.put('/api/priest/streams/$id', body: body);
  Future<void> startStream(String id) =>
      _api.put('/api/priest/streams/$id/start');
  Future<void> endStream(String id) => _api.put('/api/priest/streams/$id/end');
  Future<void> deleteStream(String id) =>
      _api.delete('/api/priest/streams/$id');

  Future<List<Json>> content() async =>
      asJsonList(asJson(await _api.get('/api/priest/content'))['content']);
  Future<void> addContent(Json body) =>
      _api.post('/api/priest/content', body: body);
  Future<void> deleteContent(String id) =>
      _api.delete('/api/priest/content/$id');

  Future<List<Json>> portfolio() async =>
      asJsonList(asJson(await _api.get('/api/priest/portfolio'))['portfolio']);
  Future<void> addPortfolio(String url, String caption) => _api.post(
    '/api/priest/portfolio',
    body: {'url': url, 'type': 'image', 'caption': caption},
  );
  Future<void> deletePortfolio(String id) =>
      _api.delete('/api/priest/portfolio/$id');

  Future<Json> reviews() async => asJson(await _api.get('/api/priest/reviews'));
  Future<Json> earnings() async =>
      asJson(await _api.get('/api/priest/earnings'));
}

final _postsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(_studioRepoProvider).posts(),
);
final _streamsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(_studioRepoProvider).streams(),
);
final _contentProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(_studioRepoProvider).content(),
);
final _portfolioProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(_studioRepoProvider).portfolio(),
);
final _reviewsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(_studioRepoProvider).reviews(),
);
final _earningsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(_studioRepoProvider).earnings(),
);

void _push(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

/// Opens the photo library and uploads the chosen image.
Future<String?> pickAndUploadImage(BuildContext context, WidgetRef ref) async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1600,
    imageQuality: 85,
  );
  if (file == null) return null;
  try {
    return await ref.read(contentRepositoryProvider).uploadImage(file.path);
  } catch (e) {
    if (context.mounted) showSnack(context, 'Upload failed', error: true);
    return null;
  }
}

/// "Studio" tab for priests: everything they publish and earn.
class PriestStudioTab extends StatelessWidget {
  const PriestStudioTab({super.key});

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        Icons.forum_rounded,
        'Posts',
        'Share thoughts & photos',
        AppColors.peacock,
        const _PostsScreen(),
      ),
      (
        Icons.live_tv_rounded,
        'Live streams',
        'Schedule & go live',
        AppColors.sindoor,
        const _StreamsScreen(),
      ),
      (
        Icons.auto_stories_rounded,
        'Teachings',
        'Mantras, audio, video',
        AppColors.indigo,
        const _ContentScreen(),
      ),
      (
        Icons.photo_library_rounded,
        'Portfolio',
        'Photos of your pujas',
        AppColors.lotus,
        const _PortfolioScreen(),
      ),
      (
        Icons.star_rounded,
        'Reviews',
        'What devotees say',
        AppColors.goldDark,
        const _ReviewsScreen(),
      ),
      (
        Icons.account_balance_wallet_rounded,
        'Earnings',
        'Bookings & classes',
        AppColors.leaf,
        const _EarningsScreen(),
      ),
    ];
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      physics: const BouncingScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 1.1,
      ),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final (icon, title, sub, color, screen) = items[i];
        return SoftCard(
          onTap: () => _push(context, screen),
          shadowTint: color,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconBubble(icon: icon, color: color, size: 46),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ).enter(index: i);
      },
    );
  }
}

// ---------------------------------------------------------------- posts

class _PostsScreen extends ConsumerWidget {
  const _PostsScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(_postsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My posts')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.saffron,
        foregroundColor: Colors.white,
        onPressed: () async {
          final ok = await _push2<bool>(context, const _ComposePostScreen());
          if (ok == true) ref.invalidate(_postsProvider);
        },
        icon: const Icon(Icons.edit_rounded),
        label: const Text('New post'),
      ),
      body: AsyncView(
        value: posts,
        onRetry: () => ref.invalidate(_postsProvider),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.forum_rounded,
                message:
                    'Share a thought, a festival wish or a photo from '
                    'today’s puja — devotees see it in their feed.',
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (_, i) => PostCard(
                  key: ValueKey(list[i].id),
                  post: list[i],
                  onDelete: () async {
                    if (!await confirmDialog(
                      context,
                      title: 'Delete this post?',
                    )) {
                      return;
                    }
                    if (!context.mounted) return;
                    final ok = await runWithFeedback(
                      context,
                      () =>
                          ref.read(_studioRepoProvider).deletePost(list[i].id),
                      success: 'Post deleted',
                    );
                    if (ok) ref.invalidate(_postsProvider);
                  },
                ),
              ),
      ),
    );
  }
}

Future<T?> _push2<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));

class _ComposePostScreen extends ConsumerStatefulWidget {
  const _ComposePostScreen();

  @override
  ConsumerState<_ComposePostScreen> createState() => _ComposePostScreenState();
}

class _ComposePostScreenState extends ConsumerState<_ComposePostScreen> {
  final _text = TextEditingController();
  String? _image;
  bool _uploading = false;
  bool _posting = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canPost = _text.text.trim().isNotEmpty || _image != null;
    return Scaffold(
      appBar: AppBar(title: const Text('New post')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _text,
            autofocus: true,
            minLines: 5,
            maxLines: 12,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText:
                  'Share a teaching, a festival greeting, or what happened '
                  'at today’s puja…',
            ),
          ),
          const SizedBox(height: 14),
          if (_image != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 4 / 3,
                    child: AppImage(url: _image),
                  ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                      ),
                      onPressed: () => setState(() => _image = null),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                ],
              ),
            )
          else
            OutlinedButton.icon(
              onPressed: _uploading
                  ? null
                  : () async {
                      setState(() => _uploading = true);
                      final url = await pickAndUploadImage(context, ref);
                      if (mounted) {
                        setState(() {
                          _uploading = false;
                          _image = url ?? _image;
                        });
                      }
                    },
              icon: _uploading
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_photo_alternate_rounded),
              label: Text(_uploading ? 'Uploading…' : 'Add a photo'),
            ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: GradientButton(
          label: 'Publish',
          icon: Icons.send_rounded,
          loading: _posting,
          onPressed: !canPost
              ? null
              : () async {
                  setState(() => _posting = true);
                  final ok = await runWithFeedback(
                    context,
                    () => ref
                        .read(_studioRepoProvider)
                        .createPost(_text.text.trim(), _image),
                    success: 'Posted 🙏',
                  );
                  if (!context.mounted) return;
                  setState(() => _posting = false);
                  if (ok) Navigator.pop(context, true);
                },
        ),
      ),
    );
  }
}

// -------------------------------------------------------------- streams

class _StreamsScreen extends ConsumerWidget {
  const _StreamsScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streams = ref.watch(_streamsProvider);
    final repo = ref.read(_studioRepoProvider);

    Future<void> act(Future<void> Function() f, String msg) async {
      if (await runWithFeedback(context, f, success: msg)) {
        ref.invalidate(_streamsProvider);
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Live streams')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.sindoor,
        foregroundColor: Colors.white,
        onPressed: () async {
          final ok = await _streamSheet(context, ref);
          if (ok == true) ref.invalidate(_streamsProvider);
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Schedule'),
      ),
      body: AsyncView(
        value: streams,
        onRetry: () => ref.invalidate(_streamsProvider),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.live_tv_rounded,
                message:
                    'Stream your aarti or puja on YouTube and schedule it '
                    'here — devotees can set reminders and join from the app.',
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final s = list[i];
                  return SoftCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                s.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            StatusChip(s.status),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            titleCase(s.streamType),
                            if (s.scheduledAt != null) dateTime(s.scheduledAt),
                          ].join(' · '),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (s.youtubeUrl.isEmpty && !s.isEnded) ...[
                          const SizedBox(height: 8),
                          const Text(
                            'Add your YouTube link so devotees can watch.',
                            style: TextStyle(
                              color: AppColors.sindoor,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (s.status == 'scheduled') ...[
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.sindoor,
                                ),
                                onPressed: () => act(
                                  () => repo.startStream(s.id),
                                  'You’re live — reminders sent',
                                ),
                                icon: const Icon(Icons.sensors_rounded),
                                label: const Text('Go live'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final ok = await _streamSheet(
                                    context,
                                    ref,
                                    existing: s,
                                  );
                                  if (ok == true) {
                                    ref.invalidate(_streamsProvider);
                                  }
                                },
                                icon: const Icon(Icons.edit_rounded),
                                label: const Text('Edit'),
                              ),
                            ],
                            if (s.isLive)
                              FilledButton.icon(
                                onPressed: () => act(
                                  () => repo.endStream(s.id),
                                  'Stream ended',
                                ),
                                icon: const Icon(Icons.stop_rounded),
                                label: const Text('End stream'),
                              ),
                            if (s.youtubeUrl.isNotEmpty)
                              OutlinedButton.icon(
                                onPressed: () =>
                                    openWatchLink(context, s.youtubeUrl),
                                icon: const Icon(Icons.open_in_new_rounded),
                                label: const Text('Open'),
                              ),
                            if (!s.isLive)
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.danger,
                                ),
                                onPressed: () async {
                                  if (await confirmDialog(
                                        context,
                                        title: 'Delete this stream?',
                                      ) &&
                                      context.mounted) {
                                    await act(
                                      () => repo.deleteStream(s.id),
                                      'Stream deleted',
                                    );
                                  }
                                },
                                icon: const Icon(Icons.delete_outline_rounded),
                                label: const Text('Delete'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ).enter(index: i);
                },
              ),
      ),
    );
  }
}

Future<bool?> _streamSheet(
  BuildContext context,
  WidgetRef ref, {
  LiveStream? existing,
}) {
  final title = TextEditingController(text: existing?.title);
  final desc = TextEditingController(text: existing?.description);
  final url = TextEditingController(text: existing?.youtubeUrl);
  var type = existing?.streamType ?? 'aarti';
  var when =
      existing?.scheduledAt ?? DateTime.now().add(const Duration(hours: 1));
  var saving = false;
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.viewInsetsOf(ctx).bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing == null ? 'Schedule a stream' : 'Edit stream',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: title,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  hintText: 'Sandhya aarti from Kashi',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: desc,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: url,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'YouTube live link',
                  hintText: 'https://youtube.com/live/…',
                  prefixIcon: Icon(Icons.smart_display_rounded),
                ),
              ),
              if (existing == null) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final t in const [
                      'aarti',
                      'puja',
                      'discourse',
                      'class',
                    ])
                      ChoiceChip(
                        label: Text(titleCase(t)),
                        selected: type == t,
                        onSelected: (_) => set(() => type = t),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_rounded),
                title: Text(dateTime(when)),
                subtitle: const Text('Starts at'),
                trailing: const Icon(Icons.edit_calendar_rounded),
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: when,
                    firstDate: DateTime.now().subtract(const Duration(days: 1)),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (d == null || !ctx.mounted) return;
                  final t = await showTimePicker(
                    context: ctx,
                    initialTime: TimeOfDay.fromDateTime(when),
                  );
                  if (t == null) return;
                  set(
                    () => when = DateTime(
                      d.year,
                      d.month,
                      d.day,
                      t.hour,
                      t.minute,
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              GradientButton(
                label: existing == null ? 'Schedule' : 'Save',
                loading: saving,
                onPressed: () async {
                  if (title.text.trim().isEmpty) {
                    showSnack(ctx, 'Please add a title', error: true);
                    return;
                  }
                  set(() => saving = true);
                  final repo = ref.read(_studioRepoProvider);
                  final body = {
                    'title': title.text.trim(),
                    'description': desc.text.trim(),
                    'youtube_url': url.text.trim(),
                  };
                  final ok = await runWithFeedback(
                    ctx,
                    () => existing == null
                        ? repo.createStream({
                            ...body,
                            'stream_type': type,
                            'scheduled_at': when.toUtc().toIso8601String(),
                          })
                        : repo.updateStream(existing.id, {
                            ...body,
                            'scheduled_time': when.toUtc().toIso8601String(),
                          }),
                    success: existing == null ? 'Stream scheduled' : 'Saved',
                  );
                  if (!ctx.mounted) return;
                  set(() => saving = false);
                  if (ok) Navigator.pop(ctx, true);
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// -------------------------------------------------------------- content

class _ContentScreen extends ConsumerWidget {
  const _ContentScreen();

  static const _types = {
    'text': (Icons.article_rounded, AppColors.indigo),
    'audio': (Icons.headphones_rounded, AppColors.saffronDark),
    'video': (Icons.smart_display_rounded, AppColors.sindoor),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(_contentProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Teachings')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.indigo,
        foregroundColor: Colors.white,
        onPressed: () async {
          final ok = await _push2<bool>(context, const _AddContentScreen());
          if (ok == true) ref.invalidate(_contentProvider);
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add'),
      ),
      body: AsyncView(
        value: items,
        onRetry: () => ref.invalidate(_contentProvider),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.auto_stories_rounded,
                message:
                    'Publish mantras with meaning, short discourses, or '
                    'links to your recordings.',
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final c = list[i];
                  final (icon, color) =
                      _types[str(c['content_type'])] ?? _types['text']!;
                  return SoftCard(
                    shadowTint: color,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconBubble(icon: icon, color: color, size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                str(c['title']),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15.5,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${str(c['category'], 'General')} · '
                                '${integer(c['views'])} views',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              if (str(c['text_content']).isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  str(c['text_content']),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(height: 1.4),
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () async {
                            if (!await confirmDialog(
                                  context,
                                  title: 'Delete “${str(c['title'])}”?',
                                ) ||
                                !context.mounted) {
                              return;
                            }
                            final ok = await runWithFeedback(
                              context,
                              () => ref
                                  .read(_studioRepoProvider)
                                  .deleteContent(str(c['id'])),
                            );
                            if (ok) ref.invalidate(_contentProvider);
                          },
                        ),
                      ],
                    ),
                  ).enter(index: i);
                },
              ),
      ),
    );
  }
}

class _AddContentScreen extends ConsumerStatefulWidget {
  const _AddContentScreen();

  @override
  ConsumerState<_AddContentScreen> createState() => _AddContentScreenState();
}

class _AddContentScreenState extends ConsumerState<_AddContentScreen> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _text = TextEditingController();
  final _url = TextEditingController();
  String _type = 'text';
  String _category = 'Mantra';
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_title, _desc, _text, _url]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New teaching')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'text',
                label: Text('Text'),
                icon: Icon(Icons.article_rounded),
              ),
              ButtonSegment(
                value: 'audio',
                label: Text('Audio'),
                icon: Icon(Icons.headphones_rounded),
              ),
              ButtonSegment(
                value: 'video',
                label: Text('Video'),
                icon: Icon(Icons.smart_display_rounded),
              ),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final c in const [
                'Mantra',
                'Stotra',
                'Discourse',
                'Ritual guide',
                'Festival',
              ])
                ChoiceChip(
                  label: Text(c),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _desc,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Short description'),
          ),
          const SizedBox(height: 10),
          if (_type == 'text')
            TextField(
              controller: _text,
              minLines: 6,
              maxLines: 16,
              decoration: const InputDecoration(
                labelText: 'Text',
                hintText: 'The mantra, its meaning and how to chant it…',
                alignLabelWithHint: true,
              ),
            )
          else
            TextField(
              controller: _url,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: _type == 'audio' ? 'Audio link' : 'Video link',
                hintText: 'https://…',
              ),
            ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: GradientButton(
          label: 'Publish',
          loading: _saving,
          onPressed: () async {
            if (_title.text.trim().isEmpty) {
              showSnack(context, 'Please add a title', error: true);
              return;
            }
            setState(() => _saving = true);
            final ok = await runWithFeedback(
              context,
              () => ref.read(_studioRepoProvider).addContent({
                'title': _title.text.trim(),
                'description': _desc.text.trim(),
                'content_type': _type,
                'category': _category,
                'text_content': _text.text.trim(),
                'media_url': _url.text.trim(),
              }),
              success: 'Published',
            );
            if (!context.mounted) return;
            setState(() => _saving = false);
            if (ok) Navigator.pop(context, true);
          },
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ portfolio

class _PortfolioScreen extends ConsumerStatefulWidget {
  const _PortfolioScreen();

  @override
  ConsumerState<_PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends ConsumerState<_PortfolioScreen> {
  bool _uploading = false;

  Future<void> _add() async {
    setState(() => _uploading = true);
    final url = await pickAndUploadImage(context, ref);
    if (!mounted) return;
    setState(() => _uploading = false);
    if (url == null) return;
    final caption =
        await promptText(
          context,
          title: 'Caption',
          hint: 'Griha pravesh, Pune',
        ) ??
        '';
    if (!mounted) return;
    final ok = await runWithFeedback(
      context,
      () => ref.read(_studioRepoProvider).addPortfolio(url, caption),
      success: 'Added to your portfolio',
    );
    if (ok) ref.invalidate(_portfolioProvider);
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(_portfolioProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Portfolio')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.lotus,
        foregroundColor: Colors.white,
        onPressed: _uploading ? null : _add,
        icon: _uploading
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.add_photo_alternate_rounded),
        label: Text(_uploading ? 'Uploading…' : 'Add photo'),
      ),
      body: AsyncView(
        value: items,
        onRetry: () => ref.invalidate(_portfolioProvider),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.photo_library_rounded,
                message:
                    'Photos of pujas you’ve performed help devotees choose '
                    'you. Add a few!',
              )
            : GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                ),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final p = list[i];
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AppImage(url: strOrNull(p['url'])),
                        if (str(p['caption']).isNotEmpty)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(10, 16, 10, 8),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Colors.transparent, Colors.black54],
                                ),
                              ),
                              child: Text(
                                str(p['caption']),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          right: 4,
                          top: 4,
                          child: IconButton.filled(
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black45,
                            ),
                            iconSize: 18,
                            onPressed: () async {
                              if (!await confirmDialog(
                                    context,
                                    title: 'Remove this photo?',
                                  ) ||
                                  !context.mounted) {
                                return;
                              }
                              final ok = await runWithFeedback(
                                context,
                                () => ref
                                    .read(_studioRepoProvider)
                                    .deletePortfolio(str(p['id'])),
                              );
                              if (ok) ref.invalidate(_portfolioProvider);
                            },
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ),
                      ],
                    ),
                  ).enter(index: i);
                },
              ),
      ),
    );
  }
}

// -------------------------------------------------------------- reviews

class _ReviewsScreen extends ConsumerWidget {
  const _ReviewsScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(_reviewsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Reviews')),
      body: AsyncView(
        value: data,
        onRetry: () => ref.invalidate(_reviewsProvider),
        data: (j) {
          final reviews = asJsonList(j['reviews']);
          final dist = asJson(j['distribution']);
          final total = integer(j['total'], reviews.length);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              SoftCard(
                gradient: AppColors.goldGradient,
                child: Row(
                  children: [
                    Column(
                      children: [
                        Text(
                          total == 0
                              ? '–'
                              : dbl(j['avg_rating']).toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 42,
                            fontWeight: FontWeight.w900,
                            color: AppColors.maroonDark,
                          ),
                        ),
                        Text(
                          '$total review${total == 1 ? '' : 's'}',
                          style: const TextStyle(color: AppColors.maroonDark),
                        ),
                      ],
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        children: [
                          for (var s = 5; s >= 1; s--)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                children: [
                                  Text(
                                    '$s★',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.maroonDark,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        minHeight: 7,
                                        value: total == 0
                                            ? 0
                                            : integer(dist['$s']) / total,
                                        color: AppColors.maroon,
                                        backgroundColor: Colors.white54,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ).enter(),
              const SizedBox(height: 16),
              if (reviews.isEmpty)
                const EmptyState(
                  icon: Icons.star_outline_rounded,
                  message:
                      'Reviews appear here after devotees rate completed '
                      'bookings.',
                ),
              for (final (i, r) in reviews.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SoftCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Avatar(name: str(r['user_name']), radius: 16),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                str(r['user_name'], 'Devotee'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              '★' * integer(r['rating']),
                              style: const TextStyle(color: AppColors.goldDark),
                            ),
                          ],
                        ),
                        if (str(r['service_name']).isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Pill(
                            label: str(r['service_name']),
                            color: AppColors.saffronDark,
                          ),
                        ],
                        if (str(r['comment']).isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            str(r['comment']),
                            style: const TextStyle(height: 1.4),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          timeAgo(date(r['created_at'])),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ).enter(index: i + 1),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------- earnings

class _EarningsScreen extends ConsumerWidget {
  const _EarningsScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(_earningsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Earnings')),
      body: AsyncView(
        value: data,
        onRetry: () => ref.invalidate(_earningsProvider),
        data: (j) {
          final txns = asJsonList(j['transactions']);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(_earningsProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: AppColors.templeGradient,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total earnings',
                        style: TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rupees(dbl(j['total_earnings'])),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          _money('This month', dbl(j['monthly_earnings'])),
                          _money('From classes', dbl(j['class_earnings'])),
                          _money('Pending payout', dbl(j['pending_payouts'])),
                        ],
                      ),
                    ],
                  ),
                ).enter(),
                const SectionHeader(
                  'Recent',
                  padding: EdgeInsets.fromLTRB(4, 24, 4, 10),
                ),
                if (txns.isEmpty)
                  const EmptyState(
                    icon: Icons.receipt_long_rounded,
                    message: 'Completed bookings and paid classes show here.',
                  )
                else
                  SoftCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (final (i, t) in txns.indexed) ...[
                          if (i > 0)
                            const Divider(height: 1, color: AppColors.border),
                          ListTile(
                            leading: IconBubble(
                              icon: str(t['type']) == 'class'
                                  ? Icons.school_rounded
                                  : Icons.local_fire_department_rounded,
                              color: str(t['type']) == 'class'
                                  ? AppColors.indigo
                                  : AppColors.saffron,
                              size: 40,
                            ),
                            title: Text(
                              str(t['service_name'], titleCase(str(t['type']))),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(shortDate(date(t['date']))),
                            trailing: Text(
                              '+${rupees(dbl(t['amount']))}',
                              style: const TextStyle(
                                color: AppColors.success,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _money(String label, double value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          rupees(value),
          style: const TextStyle(
            color: AppColors.gold,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    ),
  );
}
