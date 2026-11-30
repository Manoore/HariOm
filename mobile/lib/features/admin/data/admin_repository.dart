import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/json.dart';

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(apiClientProvider)),
);

/// A provider (priest / astrologer / shop) awaiting approval.
class PendingProvider {
  const PendingProvider({
    required this.type,
    required this.id,
    required this.name,
    this.email = '',
    this.phone = '',
    this.detail = '',
  });

  /// `priest`, `astrologer` or `shop` (path segment for approve/reject).
  final String type;
  final String id;
  final String name;
  final String email;
  final String phone;
  final String detail;
}

class AdminUser {
  const AdminUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.isActive,
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final bool isActive;

  factory AdminUser.fromJson(Json j) => AdminUser(
        id: str(j['id']),
        name: str(j['name']),
        email: str(j['email']),
        role: str(j['role'], 'devotee'),
        isActive: boolean(j['is_active'], true),
      );
}

/// Admin API (`backend/routes/admin_new.py`, `notifications.py`).
class AdminRepository {
  AdminRepository(this._api);
  final ApiClient _api;

  /// `GET /api/admin/stats`
  Future<Json> stats() async => asJson(await _api.get('/api/admin/stats'));

  /// `GET /api/admin/pending-approvals` → `{priests, astrologers, shops}`
  Future<List<PendingProvider>> pendingApprovals() async {
    final data = asJson(await _api.get('/api/admin/pending-approvals'));
    return [
      for (final p in asJsonList(data['priests']))
        PendingProvider(
          type: 'priest',
          id: str(p['id']),
          name: str(p['name']),
          email: str(p['email']),
          phone: str(p['phone']),
          detail: strList(p['specializations']).join(', '),
        ),
      for (final a in asJsonList(data['astrologers']))
        PendingProvider(
          type: 'astrologer',
          id: str(a['id']),
          name: str(a['name']),
          email: str(a['email']),
          phone: str(a['phone']),
          detail: strList(a['specializations']).join(', '),
        ),
      for (final s in asJsonList(data['shops']))
        PendingProvider(
          type: 'shop',
          id: str(s['id']),
          name: str(s['owner_name']),
          email: str(s['email']),
          detail: str(s['shop_name']),
        ),
    ];
  }

  /// `PUT /api/admin/approve/{type}/{id}`
  Future<void> approve(String type, String id) =>
      _api.put('/api/admin/approve/$type/$id');

  /// `PUT /api/admin/reject/{type}/{id} {reason}`
  Future<void> reject(String type, String id, String reason) => _api.put(
        '/api/admin/reject/$type/$id',
        body: {'reason': reason},
      );

  /// `GET /api/admin/users?skip=&limit=`
  Future<List<AdminUser>> users({int skip = 0, int limit = 50}) async {
    final data = await _api.get(
      '/api/admin/users',
      query: {'skip': skip, 'limit': limit},
    );
    return asJsonList(asJson(data)['users']).map(AdminUser.fromJson).toList();
  }

  /// `PUT /api/admin/users/{id}/status {is_active}`
  Future<void> setUserActive(String id, bool active) => _api.put(
        '/api/admin/users/$id/status',
        body: {'is_active': active},
      );

  /// `PUT /api/admin/users/{id}/role?role=` (role is a query parameter)
  Future<void> setUserRole(String id, String role) =>
      _api.put('/api/admin/users/$id/role', query: {'role': role});

  /// `GET /api/admin/payments/dashboard`
  Future<Json> paymentsDashboard() async =>
      asJson(await _api.get('/api/admin/payments/dashboard'));

  /// `POST /api/notifications/admin/announce?title=&message=` (query
  /// parameters in the FastAPI signature; role `admin` only).
  Future<void> announce(String title, String message) => _api.post(
        '/api/notifications/admin/announce',
        query: {'title': title, 'message': message},
      );
}
