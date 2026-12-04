import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../shared/content_models.dart';
import '../../auth/application/auth_controller.dart';
import '../data/content_repository.dart';

final feedProvider = FutureProvider.autoDispose<List<FeedPost>>(
  (ref) => ref.watch(contentRepositoryProvider).feed(limit: 50),
);

/// Spiritual feed: thoughts, photos and teachings shared by priests.
class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(feedProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Spiritual Feed')),
      body: AsyncView(
        value: feed,
        loading: const SkeletonList(count: 3, itemHeight: 220),
        onRetry: () => ref.invalidate(feedProvider),
        data: (posts) => RefreshIndicator(
          color: AppColors.saffron,
          onRefresh: () => ref.refresh(feedProvider.future),
          child: posts.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 120),
                    EmptyState(
                      icon: Icons.forum_rounded,
                      message:
                          'No posts yet.\nPriests share teachings and temple '
                          'moments here — check back soon.',
                    ),
                  ],
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  itemCount: posts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (_, i) => KeyedSubtree(
                    key: ValueKey(posts[i].id),
                    child: PostCard(post: posts[i]).enter(index: i),
                  ),
                ),
        ),
      ),
    );
  }
}

/// One post with like, comment and copy actions.
class PostCard extends ConsumerStatefulWidget {
  const PostCard({super.key, required this.post, this.onDelete});
  final FeedPost post;

  /// Shown to the author (priest tools).
  final VoidCallback? onDelete;

  @override
  ConsumerState<PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<PostCard> {
  late FeedPost _post = widget.post;
  bool _liked = false;
  bool _busy = false;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    ref
        .read(contentRepositoryProvider)
        .likeStatus(_post.id)
        .then((v) {
          if (mounted) setState(() => _liked = v);
        })
        .catchError((_) {});
  }

  @override
  void didUpdateWidget(PostCard old) {
    super.didUpdateWidget(old);
    // Pull-to-refresh hands us fresh counts and timestamps.
    if (!identical(old.post, widget.post) && !_busy) _post = widget.post;
  }

  Future<void> _toggleLike() async {
    if (_busy) return;
    HapticFeedback.lightImpact();
    // Optimistic update; reconcile with the server's answer.
    setState(() {
      _busy = true;
      _liked = !_liked;
      _post = _post.copyWith(likes: _post.likes + (_liked ? 1 : -1));
    });
    try {
      final (liked, likes) = await ref
          .read(contentRepositoryProvider)
          .toggleLike(_post.id);
      if (mounted) {
        setState(() {
          _liked = liked;
          if (likes > 0 || !liked) _post = _post.copyWith(likes: likes);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _liked = !_liked;
          _post = _post.copyWith(likes: _post.likes + (_liked ? 1 : -1));
        });
        showSnack(context, 'Couldn’t update your like', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openComments() async {
    final count = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => CommentsSheet(postId: _post.id),
    );
    if (count != null && mounted) {
      setState(() => _post = _post.copyWith(comments: count));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _post;
    final long = p.content.length > 280;
    return SoftCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 6, 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.goldGradient,
                  ),
                  child: Avatar(name: p.priestName, radius: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.priestName.isEmpty ? 'Priest' : p.priestName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        timeAgo(p.createdAt),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.onDelete != null)
                  IconButton(
                    tooltip: 'Delete post',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: widget.onDelete,
                  ),
              ],
            ),
          ),
          if (p.content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: GestureDetector(
                onTap: long
                    ? () => setState(() => _expanded = !_expanded)
                    : null,
                child: Text.rich(
                  TextSpan(
                    text: long && !_expanded
                        ? '${p.content.substring(0, 260).trimRight()}… '
                        : '${p.content} ',
                    children: [
                      if (long)
                        TextSpan(
                          text: _expanded ? 'Show less' : 'Read more',
                          style: const TextStyle(
                            color: AppColors.saffronDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                  style: const TextStyle(fontSize: 15, height: 1.5),
                ),
              ),
            ),
          if (p.imageUrl != null)
            AspectRatio(
              aspectRatio: 4 / 3,
              child: AppImage(
                url: p.imageUrl,
                fallbackIcon: Icons.temple_hindu_rounded,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
            child: Row(
              children: [
                _Action(
                  icon: _liked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: _liked ? AppColors.sindoor : AppColors.textSecondary,
                  label: p.likes > 0 ? '${p.likes}' : 'Pranam',
                  onTap: _toggleLike,
                ),
                _Action(
                  icon: Icons.mode_comment_outlined,
                  label: p.comments > 0 ? '${p.comments}' : 'Comment',
                  onTap: _openComments,
                ),
                const Spacer(),
                _Action(
                  icon: Icons.copy_rounded,
                  label: 'Copy',
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: p.content));
                    showSnack(context, 'Copied');
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppColors.textSecondary,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      style: TextButton.styleFrom(foregroundColor: color),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
        child: Icon(icon, key: ValueKey(icon), size: 21),
      ),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    );
  }
}

/// Bottom sheet with a post's comments and a reply box. Pops with the new
/// comment count.
class CommentsSheet extends ConsumerStatefulWidget {
  const CommentsSheet({super.key, required this.postId});
  final String postId;

  @override
  ConsumerState<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<CommentsSheet> {
  final _text = TextEditingController();
  List<PostComment>? _comments;
  String? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await ref
          .read(contentRepositoryProvider)
          .comments(widget.postId);
      if (mounted) setState(() => _comments = list);
    } catch (e) {
      if (mounted) setState(() => _error = 'Couldn’t load comments');
    }
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final ok = await runWithFeedback(
      context,
      () => ref.read(contentRepositoryProvider).addComment(widget.postId, text),
    );
    if (ok) {
      _text.clear();
      await _load();
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authControllerProvider).value;
    final list = _comments;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _comments?.length);
      },
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 8, 6),
                child: Row(
                  children: [
                    Text(
                      'Comments',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context, list?.length),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _error != null
                    ? ErrorState(message: _error!, onRetry: _load)
                    : list == null
                    ? const SkeletonList(count: 3, itemHeight: 60)
                    : list.isEmpty
                    ? const EmptyState(
                        icon: Icons.chat_bubble_outline_rounded,
                        message: 'Be the first to share a thought 🙏',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: list.length,
                        itemBuilder: (_, i) {
                          final c = list[i];
                          final mine = me != null && c.userId == me.id;
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Avatar(name: c.userName, radius: 18),
                            title: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    c.userName,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  timeAgo(c.createdAt),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Text(
                              c.text,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                height: 1.35,
                              ),
                            ),
                            trailing: mine
                                ? IconButton(
                                    tooltip: 'Delete',
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 20,
                                    ),
                                    onPressed: () async {
                                      final ok = await runWithFeedback(
                                        context,
                                        () => ref
                                            .read(contentRepositoryProvider)
                                            .deleteComment(widget.postId, c.id),
                                      );
                                      if (ok) _load();
                                    },
                                  )
                                : null,
                          );
                        },
                      ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _text,
                          textCapitalization: TextCapitalization.sentences,
                          minLines: 1,
                          maxLines: 4,
                          onSubmitted: (_) => _send(),
                          decoration: const InputDecoration(
                            hintText: 'Add a comment…',
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.saffron,
                        ),
                        onPressed: _sending ? null : _send,
                        icon: _sending
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                      ),
                    ],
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
