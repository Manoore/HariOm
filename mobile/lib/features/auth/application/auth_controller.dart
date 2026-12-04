import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../push/push_service.dart';
import '../data/auth_repository.dart';
import '../data/identity_gateway.dart';
import '../data/local_dev_identity.dart';
import '../domain/app_user.dart';

/// Overridden in `main.dart` with [FirebaseIdentityGateway] (and with fakes
/// in tests).
final identityGatewayProvider = Provider<IdentityGateway>(
  (ref) => throw UnimplementedError('identityGatewayProvider not overridden'),
);

/// Current signed-in backend user, or null when signed out.
final authControllerProvider = AsyncNotifierProvider<AuthController, AppUser?>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<AppUser?> {
  IdentityGateway get _identity => ref.read(identityGatewayProvider);
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  Future<AppUser?> build() async {
    final id = await _identity.restore();
    if (id == null) return null;
    final AppUser user;
    try {
      user = LocalDevIdentityGateway.isLocal(id)
          ? await _repo.me()
          : await _repo.sync(id);
    } on ApiException catch (e) {
      // A saved session the backend no longer accepts (expired, account
      // removed): sign out and show login rather than retrying forever on
      // the splash screen.
      if (!e.isUnauthorized) rethrow;
      await _identity.signOut().catchError((_) {});
      return null;
    }
    final push = ref.read(pushServiceProvider);
    unawaited(Future(push.register));
    return user;
  }

  Future<void> signInWithEmail(String email, String password) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final id = await _identity.signInWithEmail(email.trim(), password);
      return _repo.sync(id);
    });
    _afterLogin();
  }

  /// Debug builds only: signs in to a local backend's seeded account
  /// (priest, astrologer, shop owner, admin) with its own password login.
  Future<void> signInLocal(String email, String password) async {
    final gateway = _identity;
    if (gateway is! LocalDevIdentityGateway) return;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final token = await _repo.backendLogin(email.trim(), password);
      await gateway.useBackendToken(token, email.trim());
      return _repo.me();
    });
    _afterLogin();
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? phone,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final id = await _identity.registerWithEmail(
        email.trim(),
        password,
        name.trim(),
      );
      return _repo.register(id, name: name.trim(), role: role, phone: phone);
    });
    _afterLogin();
  }

  /// [role] is only applied when the Google account is new to the backend,
  /// as in `loginWithGoogle(selectedRole)` on the web.
  Future<void> signInWithGoogle({UserRole? role}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final id = await _identity.signInWithGoogle();
      return _repo.sync(id, role: role);
    });
    _afterLogin();
  }

  /// Finishes a phone-OTP sign-in once Firebase has verified the number
  /// (typed code or Android auto-retrieval). Syncs like `verifyOTPAndSignIn`
  /// in `AuthContext.js`: phone as the email placeholder, `auth_type:
  /// "phone"`, and [name]/[role] when signing up.
  Future<void> completePhoneSignIn(
    AuthIdentity identity, {
    UserRole? role,
    String? name,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() {
      final named = (name != null && name.trim().isNotEmpty)
          ? AuthIdentity(
              uid: identity.uid,
              email: identity.email,
              displayName: name.trim(),
              photoUrl: identity.photoUrl,
              phoneNumber: identity.phoneNumber,
            )
          : identity;
      return _repo.sync(named, role: role);
    });
    _afterLogin();
  }

  Future<void> sendPasswordReset(String email) =>
      _identity.sendPasswordReset(email.trim());

  Future<void> refreshUser() async {
    final current = state.value;
    if (current == null) return;
    try {
      state = AsyncData(await _repo.me());
    } catch (_) {
      // keep the existing user
    }
  }

  Future<void> signOut() async {
    try {
      await ref.read(pushServiceProvider).unregister();
    } catch (_) {}
    await _identity.signOut();
    state = const AsyncData(null);
  }

  void _afterLogin() {
    if (state.hasError) {
      // Firebase may have signed in even though the backend sync failed;
      // sign out so the two never disagree about who is logged in.
      unawaited(_identity.signOut().catchError((_) {}));
      return;
    }
    if (state.value != null) {
      unawaited(ref.read(pushServiceProvider).register());
    }
  }
}
