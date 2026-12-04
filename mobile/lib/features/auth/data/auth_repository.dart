import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../domain/app_user.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);

/// Backend side of auth: `backend/routes/auth_new.py`.
class AuthRepository {
  AuthRepository(this._api);
  final ApiClient _api;

  /// `POST /api/auth/firebase-sync` — creates the user on first login (with
  /// [role] for new provider sign-ups) or returns the existing record. Same
  /// body as `AuthContext.js`.
  Future<AppUser> sync(AuthIdentity id, {UserRole? role}) async {
    final email = id.email ?? id.phoneNumber;
    final data = await _api.post(
      '/api/auth/firebase-sync',
      body: {
        'firebase_uid': id.uid,
        'email': ?email,
        'name': _displayName(id),
        'photo_url': ?id.photoUrl,
        'phone': ?id.phoneNumber,
        if (id.phoneNumber != null) 'auth_type': 'phone',
        if (role != null) 'role': role.apiValue,
      },
    );
    return AppUser.fromJson(asJson(asJson(data)['user']));
  }

  /// Creates the backend user right after an email sign-up.
  ///
  /// Uses `firebase-sync` (with the chosen role) rather than
  /// `firebase-register`, because only sync also creates the priest /
  /// astrologer / shop profile that the provider dashboards need (see
  /// README "Backend changes needed"). Sync takes the phone number from the
  /// verified token, so a typed phone is saved afterwards via the profile.
  Future<AppUser> register(
    AuthIdentity id, {
    required String name,
    required UserRole role,
    String? phone,
  }) async {
    final named = AuthIdentity(
      uid: id.uid,
      email: id.email,
      displayName: name,
      photoUrl: id.photoUrl,
      phoneNumber: id.phoneNumber,
    );
    final user = await sync(named, role: role);
    if (phone != null && phone.trim().isNotEmpty) {
      try {
        await updateProfile({'phone': phone.trim()});
      } on ApiException {
        // Non-fatal: the user can add it later in Settings.
      }
    }
    return user;
  }

  /// `POST /api/auth/login` — the backend's own email/password login, used
  /// only by the debug "local test accounts" sign-in. Returns its JWT.
  Future<String> backendLogin(String email, String password) async {
    final data = await _api.post(
      '/api/auth/login',
      body: {'email': email, 'password': password},
    );
    return str(asJson(data)['token']);
  }

  /// `GET /api/auth/me`.
  Future<AppUser> me() async =>
      AppUser.fromJson(asJson(await _api.get('/api/auth/me')));

  /// `PUT /api/users/profile`.
  Future<void> updateProfile(Map<String, dynamic> fields) =>
      _api.put('/api/users/profile', body: fields);

  String _displayName(AuthIdentity id) {
    if (id.displayName != null && id.displayName!.trim().isNotEmpty) {
      return id.displayName!;
    }
    if (id.email != null) return id.email!.split('@').first;
    return id.phoneNumber ?? 'User';
  }
}
