import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hariom_app/core/api/api_client.dart';
import 'package:hariom_app/features/auth/application/auth_controller.dart';
import 'package:hariom_app/features/auth/data/identity_gateway.dart';
import 'package:hariom_app/features/auth/domain/app_user.dart';
import 'package:hariom_app/features/auth/presentation/splash_screen.dart';
import 'package:hariom_app/features/payments/payment_gateway.dart';

/// A request the app sent to the fake backend.
class RecordedRequest {
  RecordedRequest(this.method, this.path, this.query, this.body, this.headers);
  final String method;
  final String path;
  final Map<String, dynamic> query;
  final dynamic body;
  final Map<String, dynamic> headers;

  @override
  String toString() => '$method $path $query $body';
}

typedef Handler = Object? Function(RecordedRequest req);

/// In-memory stand-in for the FastAPI backend. Routes are keyed by
/// `"METHOD /path"`; unknown routes answer 404 `{"detail": "Not Found"}`.
/// Exercises the real repositories, JSON parsing and auth interceptor.
class FakeBackend implements HttpClientAdapter {
  final Map<String, Handler> routes = {};
  final List<RecordedRequest> requests = [];

  void on(String method, String path, Handler handler) =>
      routes['$method $path'] = handler;

  List<RecordedRequest> sent(String method, String path) => requests
      .where((r) => r.method == method && r.path == path)
      .toList();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    dynamic body = options.data;
    if (body is String && body.isNotEmpty) body = jsonDecode(body);
    final req = RecordedRequest(
      options.method,
      options.uri.path,
      options.uri.queryParameters,
      body,
      options.headers,
    );
    requests.add(req);
    final handler = routes['${options.method} ${options.uri.path}'];
    if (handler == null) {
      return _json({'detail': 'Not Found'}, 404);
    }
    final result = handler(req);
    if (result is ApiError) return _json({'detail': result.detail}, result.status);
    return _json(result ?? <String, dynamic>{}, 200);
  }

  ResponseBody _json(Object data, int status) => ResponseBody.fromString(
        jsonEncode(data),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

class ApiError {
  const ApiError(this.status, this.detail);
  final int status;
  final String detail;
}

class FakeIdentityGateway implements IdentityGateway {
  FakeIdentityGateway({this.restored});

  AuthIdentity? restored;
  final calls = <String>[];
  Object? signInError;

  static const identity = AuthIdentity(
    uid: 'fb-uid-1',
    email: 'devi@example.com',
    displayName: 'Devi',
  );

  @override
  Future<AuthIdentity?> restore() async => restored;

  @override
  Future<String?> idToken({bool forceRefresh = false}) async =>
      forceRefresh ? 'refreshed-token' : 'firebase-id-token';

  @override
  Future<AuthIdentity> signInWithEmail(String email, String password) async {
    calls.add('email:$email');
    if (signInError != null) throw signInError!;
    return AuthIdentity(uid: 'fb-uid-1', email: email, displayName: 'Devi');
  }

  @override
  Future<AuthIdentity> registerWithEmail(
    String email,
    String password,
    String displayName,
  ) async {
    calls.add('register:$email:$displayName');
    return AuthIdentity(uid: 'fb-uid-2', email: email, displayName: displayName);
  }

  @override
  Future<AuthIdentity> signInWithGoogle() async {
    calls.add('google');
    return identity;
  }

  /// Controller for the current phone verification; tests push events.
  StreamController<PhoneVerificationEvent>? phoneEvents;
  static const validOtp = '123456';

  static AuthIdentity phoneIdentity(String phone) =>
      AuthIdentity(uid: 'fb-phone-1', phoneNumber: phone);

  @override
  Stream<PhoneVerificationEvent> verifyPhone(
    String phoneE164, {
    int? resendToken,
  }) {
    calls.add(
      'phone:$phoneE164${resendToken != null ? ':resend=$resendToken' : ''}',
    );
    phoneEvents = StreamController<PhoneVerificationEvent>();
    return phoneEvents!.stream;
  }

  @override
  Future<AuthIdentity> confirmSmsCode(
    String verificationId,
    String smsCode,
  ) async {
    calls.add('otp:$verificationId:$smsCode');
    if (smsCode != validOtp) {
      throw FirebaseAuthException(code: 'invalid-verification-code');
    }
    return phoneIdentity('+919876543210');
  }

  @override
  Future<void> sendPasswordReset(String email) async =>
      calls.add('reset:$email');

  @override
  Future<void> signOut() async => calls.add('signOut');
}

class FakePaymentGateway implements PaymentGateway {
  final checkouts = <RazorpayCheckout>[];
  Object? error;

  @override
  Future<RazorpayResult> pay(RazorpayCheckout checkout) async {
    checkouts.add(checkout);
    if (error != null) throw error!;
    return RazorpayResult(
      paymentId: 'pay_TEST123',
      orderId: checkout.orderId,
      signature: 'sig_TEST',
    );
  }
}

Map<String, dynamic> userJson(String role, {String name = 'Devi'}) => {
      'id': 'u1',
      'name': name,
      'email': 'devi@example.com',
      'role': role,
      'firebase_uid': 'fb-uid-1',
    };

/// Provider overrides wiring the app to [backend] and fake auth/payments.
List<Override> testOverrides(
  FakeBackend backend, {
  FakeIdentityGateway? identity,
  FakePaymentGateway? payments,
}) {
  final id = identity ?? FakeIdentityGateway();
  return [
    splashMinDurationProvider.overrideWithValue(Duration.zero),
    identityGatewayProvider.overrideWithValue(id),
    idTokenGetterProvider.overrideWithValue(id.idToken),
    dioProvider.overrideWith((ref) {
      final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
        ..httpClientAdapter = backend;
      dio.interceptors.add(
        AuthInterceptor(dio, ref.watch(idTokenGetterProvider)),
      );
      return dio;
    }),
    paymentGatewayProvider.overrideWithValue(
      payments ?? FakePaymentGateway(),
    ),
  ];
}

/// Pumps [child] inside a MaterialApp + Scaffold with the fake backend.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget child,
  FakeBackend backend, {
  FakePaymentGateway? payments,
  List<Override> extra = const [],
  UserRole role = UserRole.devotee,
}) async {
  final identity = FakeIdentityGateway(
    restored: FakeIdentityGateway.identity,
  );
  backend.on('POST', '/api/auth/firebase-sync', (_) => {
        'user': userJson(role.apiValue),
      });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...testOverrides(backend, identity: identity, payments: payments),
        ...extra,
      ],
      child: MaterialApp(home: Scaffold(body: child)),
    ),
  );
  await tester.pumpAndSettle();
}
