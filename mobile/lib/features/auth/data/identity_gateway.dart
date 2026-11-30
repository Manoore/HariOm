import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/config/env.dart';
import '../domain/app_user.dart';

/// Abstraction over the identity provider so screens and tests do not
/// depend on Firebase directly.
abstract class IdentityGateway {
  /// Waits for the persisted session (if any) to be restored.
  Future<AuthIdentity?> restore();
  Future<String?> idToken({bool forceRefresh = false});
  Future<AuthIdentity> signInWithEmail(String email, String password);
  Future<AuthIdentity> registerWithEmail(
    String email,
    String password,
    String displayName,
  );
  Future<AuthIdentity> signInWithGoogle();
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();
}

/// Firebase Auth implementation, mirroring `frontend/src/lib/firebase.js`.
class FirebaseIdentityGateway implements IdentityGateway {
  FirebaseIdentityGateway({FirebaseAuth? auth}) : _authOverride = auth;

  final FirebaseAuth? _authOverride;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;
  bool _googleInitialized = false;

  AuthIdentity _map(User u) => AuthIdentity(
        uid: u.uid,
        email: u.email,
        displayName: u.displayName,
        photoUrl: u.photoURL,
        phoneNumber: u.phoneNumber,
      );

  @override
  Future<AuthIdentity?> restore() async {
    final user = await _auth.authStateChanges().first;
    return user == null ? null : _map(user);
  }

  @override
  Future<String?> idToken({bool forceRefresh = false}) async =>
      _auth.currentUser?.getIdToken(forceRefresh);

  @override
  Future<AuthIdentity> signInWithEmail(String email, String password) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return _map(cred.user!);
  }

  @override
  Future<AuthIdentity> registerWithEmail(
    String email,
    String password,
    String displayName,
  ) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await cred.user!.updateDisplayName(displayName);
    await cred.user!.reload();
    return _map(_auth.currentUser ?? cred.user!);
  }

  @override
  Future<AuthIdentity> signInWithGoogle() async {
    final google = GoogleSignIn.instance;
    if (!_googleInitialized) {
      await google.initialize(
        serverClientId: Env.googleServerClientId.isEmpty
            ? null
            : Env.googleServerClientId,
      );
      _googleInitialized = true;
    }
    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw Exception('Google did not return an ID token.');
    }
    final cred = await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: idToken),
    );
    return _map(cred.user!);
  }

  @override
  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  @override
  Future<void> signOut() async {
    if (_googleInitialized) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    await _auth.signOut();
  }
}

/// Converts Firebase error codes into friendly messages (as AuthScreen.js).
String friendlyAuthError(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Invalid email or password.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Please sign in.';
      case 'weak-password':
        return 'Password should be at least 6 characters.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Check your connection.';
      default:
        return e.message ?? 'Authentication failed.';
    }
  }
  if (e is GoogleSignInException) {
    if (e.code == GoogleSignInExceptionCode.canceled) {
      return 'Google sign-in was cancelled.';
    }
    return e.description ?? 'Google sign-in failed.';
  }
  final s = e.toString();
  return s.startsWith('Exception: ') ? s.substring(11) : s;
}
