import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/json.dart';
import '../../../shared/models.dart';

final commonRepositoryProvider = Provider<CommonRepository>(
  (ref) => CommonRepository(ref.watch(apiClientProvider)),
);

/// Endpoints every role uses: notifications and chat.
///
/// Chat uses REST polling rather than the `/ws/chat/{room}` WebSocket,
/// because that socket only accepts the backend's own HS256 JWT (not
/// Firebase ID tokens) — see README "Backend changes needed".
class CommonRepository {
  CommonRepository(this._api);
  final ApiClient _api;

  /// `GET /api/notifications`
  Future<List<AppNotification>> notifications() async {
    final data = await _api.get('/api/notifications');
    return asJsonList(asJson(data)['notifications'])
        .map(AppNotification.fromJson)
        .toList();
  }

  /// `GET /api/notifications/unread-count`
  Future<int> unreadCount() async {
    final data = asJson(await _api.get('/api/notifications/unread-count'));
    return integer(data['unread_count'] ?? data['count']);
  }

  /// `PUT /api/notifications/{id}/read`
  Future<void> markRead(String id) => _api.put('/api/notifications/$id/read');

  /// `PUT /api/notifications/read-all`
  Future<void> markAllRead() => _api.put('/api/notifications/read-all');

  /// `GET /api/chat/rooms`
  Future<List<ChatRoom>> chatRooms() async {
    final data = await _api.get('/api/chat/rooms');
    return asJsonList(asJson(data)['rooms']).map(ChatRoom.fromJson).toList();
  }

  /// `GET /api/chat/rooms/{id}/messages` (also marks them read)
  Future<List<ChatMessage>> messages(String roomId) async {
    final data = await _api.get('/api/chat/rooms/$roomId/messages');
    return asJsonList(asJson(data)['messages'])
        .map(ChatMessage.fromJson)
        .toList();
  }

  /// `POST /api/chat/rooms/{id}/messages {content}`
  Future<void> send(String roomId, String content) => _api.post(
        '/api/chat/rooms/$roomId/messages',
        body: {'content': content},
      );
}
