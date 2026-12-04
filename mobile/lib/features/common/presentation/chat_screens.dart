import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models.dart';
import '../../auth/application/auth_controller.dart';
import '../data/common_repository.dart';

final chatRoomsProvider = FutureProvider.autoDispose<List<ChatRoom>>(
  (ref) => ref.watch(commonRepositoryProvider).chatRooms(),
);

/// Chat rooms are created by the backend after a paid booking or order
/// (devotee ↔ priest / shop owner), like `components/Chat/ChatTab.js`.
class ChatListScreen extends ConsumerWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(chatRoomsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('sidebar.messages', 'Messages'))),
      body: AsyncView(
        value: value,
        onRetry: () => ref.invalidate(chatRoomsProvider),
        data: (rooms) => rooms.isEmpty
            ? const EmptyState(
                icon: Icons.chat_bubble_outline,
                message:
                    'No conversations yet. A chat opens after a confirmed '
                    'booking or order.',
              )
            : RefreshableList(
                onRefresh: () => ref.refresh(chatRoomsProvider.future),
                children: [
                  for (final r in rooms)
                    ListTile(
                      leading: Avatar(name: r.otherName),
                      title: Text(r.otherName),
                      subtitle: Text(
                        r.lastMessage ?? r.context,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: r.unread > 0
                          ? Badge(label: Text('${r.unread}'))
                          : (r.isActive
                              ? null
                              : const Icon(Icons.lock_outline, size: 18)),
                      onTap: () async {
                        await context.push('/chat/${r.id}', extra: r);
                        ref.invalidate(chatRoomsProvider);
                      },
                    ),
                ],
              ),
      ),
    );
  }
}

class ChatRoomScreen extends ConsumerStatefulWidget {
  const ChatRoomScreen({super.key, required this.roomId, this.room});
  final String roomId;
  final ChatRoom? room;

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  final _text = TextEditingController();
  List<ChatMessage> _messages = const [];
  bool _loading = true;
  String? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    // REST polling; see CommonRepository for why not the WebSocket.
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final msgs =
          await ref.read(commonRepositoryProvider).messages(widget.roomId);
      if (!mounted) return;
      setState(() {
        _messages = msgs;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _send() async {
    final content = _text.text.trim();
    if (content.isEmpty) return;
    _text.clear();
    final ok = await runWithFeedback(
      context,
      () => ref.read(commonRepositoryProvider).send(widget.roomId, content),
    );
    if (ok) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authControllerProvider).value?.id;
    final active = widget.room?.isActive ?? true;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.room?.otherName ?? 'Chat'),
        bottom: widget.room?.context.isNotEmpty == true
            ? PreferredSize(
                preferredSize: const Size.fromHeight(20),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    widget.room!.context,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              )
            : null,
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null && _messages.isEmpty
                    ? ErrorState(message: _error!, onRetry: _load)
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(12),
                        itemCount: _messages.length,
                        itemBuilder: (_, i) {
                          final m = _messages[_messages.length - 1 - i];
                          final mine = m.senderId == me;
                          return Align(
                            alignment: mine
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              constraints: const BoxConstraints(maxWidth: 300),
                              decoration: BoxDecoration(
                                color: mine ? AppColors.saffron : Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: mine
                                    ? null
                                    : Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.content,
                                    style: TextStyle(
                                      color: mine
                                          ? Colors.white
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    dateTime(m.createdAt),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: mine
                                          ? Colors.white70
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: active
                  ? Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _text,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            decoration: const InputDecoration(
                              hintText: 'Type a message',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: _send,
                          icon: const Icon(Icons.send),
                        ),
                      ],
                    )
                  : const Text(
                      'This conversation has ended.',
                      textAlign: TextAlign.center,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
