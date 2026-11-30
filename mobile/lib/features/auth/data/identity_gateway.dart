import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/config/env.dart';
import '../domain/app_user.dart';
import '../domain/phone_verification.dart';

export '../domain/phone_verification.dart';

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

  /// Starts SMS verification for [phoneE164]. Pass the [resendToken] from a
  /// previous [PhoneCodeSentEvent] to resend. The stream closes after a
  /// terminal event (auto-verified or failed) or when cancelled.
  Stream<PhoneVerificationEvent> verifyPhone(
    String phoneE164, {
    int? resendToken,
  });

  /// Signs in with the code the user typed.
  Future<AuthIdentity> confirmSmsCode(String verificationId, String smsCode);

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
  Stream<PhoneVerificationEvent> verifyPhone(
    String phoneE164, {
    int? resendToken,
  }) {
    late final StreamController<PhoneVerificationEvent> controller;
    var closed = false;
    void emit(PhoneVerificationEvent e, {bool terminal = false}) {
      if (closed) return;
      controller.add(e);
      if (terminal) {
        closed = true;
        controller.close();
      }
    }

    controller = StreamController<PhoneVerificationEvent>(
      onListen: () {
        _auth
            .verifyPhoneNumber(
              phoneNumber: phoneE164,
              forceResendingToken: resendToken,
              timeout: const Duration(seconds: 60),
              // Android only: SMS auto-retrieval / instant verification.
              verificationCompleted: (credential) async {
                try {
                  final cred = await _auth.signInWithCredential(credential);
                  emit(
                    PhoneAutoVerifiedEvent(_map(cred.user!)),
                    terminal: true,
                  );
                } on FirebaseAuthException catch (e) {
                  emit(
                    PhoneVerificationFailedEvent(e.code, e.message ?? ''),
                    terminal: true,
                  );
                }
              },
              verificationFailed: (e) => emit(
                PhoneVerificationFailedEvent(e.code, e.message ?? ''),
                terminal: true,
              ),
              codeSent: (id, token) => emit(PhoneCodeSentEvent(id, token)),
              codeAutoRetrievalTimeout: (id) =>
                  emit(PhoneAutoRetrievalTimeoutEvent(id)),
            )
            .catchError((Object e) {
          emit(
            PhoneVerificationFailedEvent(
              e is FirebaseAuthException ? e.code : 'unknown',
              e is FirebaseAuthException ? (e.message ?? '') : e.toString(),
            ),
            terminal: true,
          );
        });
      },
      onCancel: () => closed = true,
    );
    return controller.stream;
  }

  @override
  Future<AuthIdentity> confirmSmsCode(
    String verificationId,
    String smsCode,
  ) async {
    final cred = await _auth.signInWithCredential(
      PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      ),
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
        return phoneErrorMessage(e.code, e.message ?? 'Authentication failed.');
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
