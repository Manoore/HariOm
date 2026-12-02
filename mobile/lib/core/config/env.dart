/// Build-time configuration passed with `--dart-define`.
///
/// Example:
/// ```
/// flutter run --dart-define=API_BASE_URL=https://hariom-api.onrender.com
/// ```
class Env {
  Env._();

  /// Base URL of the FastAPI backend, without a trailing slash and without
  /// the `/api` suffix (routes already include it, e.g. `/api/auth/me`).
  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Optional Google OAuth *web* client id, needed by google_sign_in on
  /// Android to obtain an ID token that Firebase accepts.
  static const String googleServerClientId =
      String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  static bool get hasApiBaseUrl => apiBaseUrl.trim().isNotEmpty;

  static String get normalizedApiBaseUrl {
    var url = apiBaseUrl.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }
}
