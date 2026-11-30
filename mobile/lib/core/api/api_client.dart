import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import 'api_exception.dart';

/// Returns the current Firebase ID token, or null when signed out.
typedef IdTokenGetter = Future<String?> Function({bool forceRefresh});

/// Overridden in `main.dart` (and in tests) with the real token source.
final idTokenGetterProvider = Provider<IdTokenGetter>(
  (ref) => ({bool forceRefresh = false}) async => null,
);

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.normalizedApiBaseUrl,
      connectTimeout: const Duration(seconds: 20),
      // Render free instances can take a while to wake up.
      receiveTimeout: const Duration(seconds: 60),
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    ),
  );
  dio.interceptors.add(AuthInterceptor(dio, ref.watch(idTokenGetterProvider)));
  return dio;
});

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(ref.watch(dioProvider)),
);

/// Attaches `Authorization: Bearer <Firebase ID token>`, exactly like the web
/// app's `frontend/src/lib/api.js`. On a 401 it forces a token refresh once
/// and retries the request (Firebase ID tokens expire after one hour).
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._dio, this._getToken);

  final Dio _dio;
  final IdTokenGetter _getToken;
  static const _retriedKey = 'auth_retried';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // A retry already carries the freshly refreshed token.
    if (options.extra[_retriedKey] == true) return handler.next(options);
    try {
      final token = await _getToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    } catch (_) {
      // Proceed unauthenticated; public endpoints still work.
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final req = err.requestOptions;
    if (err.response?.statusCode == 401 && req.extra[_retriedKey] != true) {
      try {
        final fresh = await _getToken(forceRefresh: true);
        if (fresh != null && fresh.isNotEmpty) {
          req.extra[_retriedKey] = true;
          req.headers['Authorization'] = 'Bearer $fresh';
          final response = await _dio.fetch<dynamic>(req);
          return handler.resolve(response);
        }
      } catch (_) {
        // fall through to the original error
      }
    }
    handler.next(err);
  }
}

/// Thin wrapper over Dio that converts errors to [ApiException] and returns
/// decoded JSON bodies.
class ApiClient {
  ApiClient(this.dio);

  final Dio dio;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _run(() => dio.get<dynamic>(path, queryParameters: _clean(query)));

  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
  }) =>
      _run(
        () => dio.post<dynamic>(
          path,
          data: body ?? const <String, dynamic>{},
          queryParameters: _clean(query),
        ),
      );

  Future<dynamic> put(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
  }) =>
      _run(
        () => dio.put<dynamic>(
          path,
          data: body ?? const <String, dynamic>{},
          queryParameters: _clean(query),
        ),
      );

  Future<dynamic> delete(String path, {Object? body}) =>
      _run(() => dio.delete<dynamic>(path, data: body));

  Map<String, dynamic>? _clean(Map<String, dynamic>? q) {
    if (q == null) return null;
    final out = <String, dynamic>{};
    q.forEach((k, v) {
      if (v == null) return;
      if (v is String && v.isEmpty) return;
      out[k] = v;
    });
    return out;
  }

  Future<dynamic> _run(Future<Response<dynamic>> Function() call) async {
    try {
      final res = await call();
      return res.data;
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
