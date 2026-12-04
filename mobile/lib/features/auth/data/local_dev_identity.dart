import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_user.dart';
import 'identity_gateway.dart';

/// Debug-only sign-in for trying every role against a local backend.
///
/// The backend's seeded demo accounts (priest, astrologer, shop owner,
/// admin) only exist in its own database, not in Firebase, so they can't use
/// the normal sign-in. This wraps the Firebase gateway: after
/// `POST /api/auth/login` it keeps the backend's own JWT and sends that as
/// the bearer token, which `get_current_user` accepts. Everything else falls
/// through to Firebase.
///
/// Only wired up when `kDebugMode` and `--dart-define=DEV_LOGIN=true`
/// (see `main.dart`), so release builds never contain the path.
class LocalDevIdentityGateway implements IdentityGateway {
  LocalDevIdentityGateway(this._inner, this._prefs);

  final IdentityGateway _inner;
  final SharedPreferences _prefs;

  static const _tokenKey = 'dev_login_token';
  static const _emailKey = 'dev_login_email';

  /// Marks identities that came from the local login, so the auth
  /// controller loads them with `/api/auth/me` instead of `firebase-sync`.
  static const uidPrefix = 'local-dev:';

  static bool isLocal(AuthIdentity id) => id.uid.startsWith(uidPrefix);

  String? get _token => _prefs.getString(_tokenKey);

  /// Stores the backend token from `/api/auth/login`.
  Future<AuthIdentity> useBackendToken(String token, String email) async {
    await _inner.signOut().catchError((_) {});
    await _prefs.setString(_tokenKey, token);
    await _prefs.setString(_emailKey, email);
    return AuthIdentity(uid: '$uidPrefix$email', email: email);
  }

  @override
  Future<AuthIdentity?> restore() async {
    final email = _prefs.getString(_emailKey);
    if (_token != null && email != null) {
      return AuthIdentity(uid: '$uidPrefix$email', email: email);
    }
    return _inner.restore();
  }

  @override
  Future<String?> idToken({bool forceRefresh = false}) async =>
      _token ?? await _inner.idToken(forceRefresh: forceRefresh);

  @override
  Future<void> signOut() async {
    await _prefs.remove(_tokenKey);
    await _prefs.remove(_emailKey);
    await _inner.signOut();
  }

  @override
  Future<AuthIdentity> signInWithEmail(String email, String password) =>
      _inner.signInWithEmail(email, password);

  @override
  Future<AuthIdentity> registerWithEmail(
    String email,
    String password,
    String displayName,
  ) => _inner.registerWithEmail(email, password, displayName);

  @override
  Future<AuthIdentity> signInWithGoogle() => _inner.signInWithGoogle();

  @override
  Stream<PhoneVerificationEvent> verifyPhone(
    String phoneE164, {
    int? resendToken,
  }) => _inner.verifyPhone(phoneE164, resendToken: resendToken);

  @override
  Future<AuthIdentity> confirmSmsCode(String verificationId, String smsCode) =>
      _inner.confirmSmsCode(verificationId, smsCode);

  @override
  Future<void> sendPasswordReset(String email) =>
      _inner.sendPasswordReset(email);
}
