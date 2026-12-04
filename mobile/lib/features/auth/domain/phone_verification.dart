import 'app_user.dart';

/// Events from a phone-number verification started with
/// [IdentityGateway.verifyPhone]. Mirrors the four Firebase callbacks.
sealed class PhoneVerificationEvent {
  const PhoneVerificationEvent();
}

/// The SMS was sent; the user types the code. Keep [resendToken] to resend.
class PhoneCodeSentEvent extends PhoneVerificationEvent {
  const PhoneCodeSentEvent(this.verificationId, this.resendToken);
  final String verificationId;
  final int? resendToken;
}

/// Android read the SMS (or instant verification succeeded) and the user is
/// already signed in to Firebase — no code entry needed.
class PhoneAutoVerifiedEvent extends PhoneVerificationEvent {
  const PhoneAutoVerifiedEvent(this.identity);
  final AuthIdentity identity;
}

/// Android stopped waiting to read the SMS automatically. The code can still
/// be typed in manually.
class PhoneAutoRetrievalTimeoutEvent extends PhoneVerificationEvent {
  const PhoneAutoRetrievalTimeoutEvent(this.verificationId);
  final String verificationId;
}

/// Verification failed (invalid number, quota, network, …).
class PhoneVerificationFailedEvent extends PhoneVerificationEvent {
  const PhoneVerificationFailedEvent(this.code, this.message);
  final String code;
  final String message;
}

/// Normalises what the user typed into E.164 (`+919876543210`).
/// Returns null when it is clearly not a valid number.
String? toE164(String countryCode, String input) {
  final cc = '+${countryCode.replaceAll(RegExp(r'[^0-9]'), '')}';
  var digits = input.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.startsWith('+')) {
    final full = '+${digits.substring(1).replaceAll('+', '')}';
    return full.length >= 9 && full.length <= 16 ? full : null;
  }
  digits = digits.replaceAll('+', '');
  // Drop a national trunk prefix ("09876…") as people often type it.
  if (digits.startsWith('0')) digits = digits.substring(1);
  if (cc == '+91' && digits.length != 10) return null;
  if (digits.length < 6 || digits.length > 14) return null;
  return '$cc$digits';
}

/// Friendly messages for Firebase phone-auth error codes (AuthScreen.js).
String phoneErrorMessage(String code, String? fallback) {
  switch (code) {
    case 'invalid-phone-number':
    case 'missing-phone-number':
      return 'Invalid phone number. Please check and try again.';
    case 'too-many-requests':
      return 'Too many attempts. Please try again later.';
    case 'quota-exceeded':
      return 'SMS limit reached. Please try again later.';
    case 'invalid-verification-code':
      return 'Incorrect OTP. Please check the code and try again.';
    case 'session-expired':
    case 'code-expired':
      return 'This OTP has expired. Please request a new one.';
    case 'network-request-failed':
      return 'Network error. Check your connection.';
    case 'app-not-authorized':
    case 'missing-client-identifier':
      return 'Phone sign-in is not set up for this app build '
          '(check SHA fingerprints / APNs in Firebase).';
    default:
      return fallback ?? 'Phone verification failed.';
  }
}
