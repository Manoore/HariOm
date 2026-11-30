import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hariom_app/core/api/api_client.dart';
import 'package:hariom_app/core/api/api_exception.dart';
import 'package:hariom_app/core/api/json.dart';
import 'package:hariom_app/core/i18n/app_strings.dart';
import 'package:hariom_app/shared/models.dart';

import 'helpers/fake_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppStrings', () {
    test('loads the web locale files for all 10 languages', () async {
      for (final l in supportedLanguages) {
        final s = await AppStrings.load(l.code, bundle: rootBundle);
        expect(s.code, l.code, reason: 'missing assets/i18n/${l.code}.json');
        expect(s.tr('auth.login'), isNotEmpty);
      }
    });

    test('nested lookup, English fallback, interpolation', () {
      final s = AppStrings(
        'hi',
        {
          'auth': {'login': 'लॉगिन'},
          'greet': 'नमस्ते {{name}}',
        },
        {
          'auth': {'login': 'Login', 'register': 'Register'},
        },
      );
      expect(s.tr('auth.login'), 'लॉगिन');
      expect(s.tr('auth.register'), 'Register');
      expect(s.tr('missing.key', fallback: 'Fallback'), 'Fallback');
      expect(s.tr('greet', args: {'name': 'Devi'}), 'नमस्ते Devi');
    });
  });

  group('ApiException', () {
    DioException err(int status, Object data) => DioException(
          requestOptions: RequestOptions(path: '/x'),
          response: Response(
            requestOptions: RequestOptions(path: '/x'),
            statusCode: status,
            data: data,
          ),
        );

    test('reads FastAPI detail strings', () {
      final e = ApiException.fromDio(err(400, {'detail': 'Cart is empty'}));
      expect(e.message, 'Cart is empty');
      expect(e.statusCode, 400);
    });

    test('reads FastAPI validation error lists', () {
      final e = ApiException.fromDio(
        err(422, {
          'detail': [
            {'msg': 'field required'},
          ],
        }),
      );
      expect(e.message, 'field required');
    });
  });

  test('AuthInterceptor retries a 401 once with a refreshed token', () async {
    final backend = FakeBackend();
    backend.on('GET', '/api/auth/me', (req) {
      if (req.headers['Authorization'] == 'Bearer refreshed-token') {
        return {'id': 'u1', 'name': 'Devi', 'role': 'devotee'};
      }
      return const ApiError(401, 'Could not validate credentials');
    });
    final id = FakeIdentityGateway();
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..httpClientAdapter = backend;
    dio.interceptors.add(AuthInterceptor(dio, id.idToken));

    final data = await ApiClient(dio).get('/api/auth/me');
    expect(asJson(data)['name'], 'Devi');
    expect(backend.requests, hasLength(2));
  });

  test('models tolerate missing and loosely-typed fields', () {
    final c = VedicClass.fromJson({'id': 'c1', 'price': '0', 'max_students': 10});
    expect(c.isFree, isTrue);
    expect(c.availableSlots, 10);

    final o = Order.fromJson({
      'id': 'o1',
      'shop_total': 120,
      'items': [
        {'name': 'Kumkum', 'quantity': 3},
      ],
    });
    expect(o.total, 120);
    expect(o.itemSummary, 'Kumkum × 3');
  });
}
