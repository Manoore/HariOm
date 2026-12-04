import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hariom_app/app.dart';
import 'package:hariom_app/features/auth/domain/app_user.dart';
import 'package:hariom_app/features/auth/domain/phone_verification.dart';

import 'helpers/fake_backend.dart';

void main() {
  late FakeBackend backend;
  late FakeIdentityGateway identity;

  setUp(() {
    backend = FakeBackend()
      ..on('GET', '/api/notifications/unread-count', (_) => {'unread_count': 0});
    identity = FakeIdentityGateway();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: testOverrides(backend, identity: identity),
        child: const DivineApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openPhoneScreen(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const Key('phone_button')));
    await tester.tap(find.byKey(const Key('phone_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('phone_field')), findsOneWidget);
  }

  Future<void> sendOtp(WidgetTester tester, String number) async {
    await tester.enterText(find.byKey(const Key('phone_field')), number);
    await tester.tap(find.byKey(const Key('send_otp_button')));
    await tester.pump();
  }

  testWidgets(
    'login with phone OTP: +91 default, code entry, sync with phone as the '
    'email placeholder and auth_type phone, then role routing',
    (tester) async {
      backend
        ..on('POST', '/api/auth/firebase-sync', (_) => {
              'user': userJson('priest', name: 'Pandit Sharma'),
            })
        ..on('GET', '/api/priest/analytics', (_) => {
              'stats': <String, dynamic>{},
              'recent_bookings': <dynamic>[],
            });

      await pumpApp(tester);
      await openPhoneScreen(tester);
      await sendOtp(tester, '98765 43210');

      expect(identity.calls, ['phone:+919876543210']);
      identity.phoneEvents!.add(const PhoneCodeSentEvent('vid-1', 7));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('otp_field')), findsOneWidget);
      expect(find.textContaining('+919876543210'), findsWidgets);

      await tester.enterText(find.byKey(const Key('otp_field')), '123456');
      await tester.tap(find.byKey(const Key('verify_otp_button')));
      await tester.pumpAndSettle();

      expect(identity.calls, contains('otp:vid-1:123456'));
      final sync = backend.sent('POST', '/api/auth/firebase-sync').single;
      expect(sync.body['firebase_uid'], 'fb-phone-1');
      expect(sync.body['email'], '+919876543210');
      expect(sync.body['phone'], '+919876543210');
      expect(sync.body['name'], '+919876543210');
      expect(sync.body['auth_type'], 'phone');
      expect(sync.body.containsKey('role'), isFalse); // login, not signup
      expect(sync.headers['Authorization'], 'Bearer firebase-id-token');

      expect(find.text('Priest Dashboard'), findsOneWidget);
    },
  );

  testWidgets(
    'phone sign-up sends name and role; resend waits for the cooldown; '
    'Android auto-retrieval signs in without typing the code',
    (tester) async {
      backend
        ..on('POST', '/api/auth/firebase-sync', (req) => {
              'user': userJson(req.body['role'] as String),
            })
        ..on('GET', '/api/shop/dashboard', (_) => {
              'stats': <String, dynamic>{},
              'recent_orders': <dynamic>[],
            });

      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('toggle_mode')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('role_shop_owner')));
      await tester.enterText(find.byKey(const Key('name_field')), 'Ganesh Stores');
      await openPhoneScreen(tester);
      await sendOtp(tester, '9876543210');

      identity.phoneEvents!.add(const PhoneCodeSentEvent('vid-2', 42));
      await tester.pumpAndSettle();

      final resend = find.byKey(const Key('resend_otp_button'));
      expect(find.text('Resend OTP in 30s'), findsOneWidget);
      expect(tester.widget<TextButton>(resend).onPressed, isNull);

      await tester.pump(const Duration(seconds: 30));
      expect(find.text('Resend OTP'), findsOneWidget);
      await tester.tap(resend);
      await tester.pump();
      expect(identity.calls.last, 'phone:+919876543210:resend=42');

      // The resend's SMS is read automatically on Android.
      identity.phoneEvents!.add(
        PhoneAutoVerifiedEvent(
          FakeIdentityGateway.phoneIdentity('+919876543210'),
        ),
      );
      await tester.pumpAndSettle();

      final sync = backend.sent('POST', '/api/auth/firebase-sync').single;
      expect(sync.body['role'], 'shop_owner');
      expect(sync.body['name'], 'Ganesh Stores');
      expect(sync.body['auth_type'], 'phone');
      expect(identity.calls.where((c) => c.startsWith('otp:')), isEmpty);
      expect(find.text('My Shop'), findsOneWidget);
    },
  );

  testWidgets('phone sign-up requires a name first', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('toggle_mode')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('phone_button')));
    await tester.tap(find.byKey(const Key('phone_button')));
    await tester.pumpAndSettle();
    expect(find.text('Please enter your name'), findsOneWidget);
    expect(find.byKey(const Key('phone_field')), findsNothing);
  });

  testWidgets('rejects an invalid number without calling Firebase', (
    tester,
  ) async {
    await pumpApp(tester);
    await openPhoneScreen(tester);
    await sendOtp(tester, '12345');
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid mobile number'), findsOneWidget);
    expect(identity.calls, isEmpty);
  });

  testWidgets('wrong OTP and verification failures show errors', (
    tester,
  ) async {
    await pumpApp(tester);
    await openPhoneScreen(tester);
    await sendOtp(tester, '9876543210');
    identity.phoneEvents!.add(const PhoneCodeSentEvent('vid-3', 1));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('otp_field')), '000000');
    await tester.tap(find.byKey(const Key('verify_otp_button')));
    await tester.pumpAndSettle();
    expect(
      find.text('Incorrect OTP. Please check the code and try again.'),
      findsOneWidget,
    );
    expect(backend.sent('POST', '/api/auth/firebase-sync'), isEmpty);

    // Change number, then Firebase rejects the request (e.g. quota).
    await tester.tap(find.byKey(const Key('change_number_button')));
    await tester.pumpAndSettle();
    await sendOtp(tester, '9876543210');
    identity.phoneEvents!.add(
      const PhoneVerificationFailedEvent('quota-exceeded', 'quota'),
    );
    await tester.pumpAndSettle();
    expect(find.text('SMS limit reached. Please try again later.'), findsOneWidget);
    expect(find.byKey(const Key('send_otp_button')), findsOneWidget);

    // Dispose the screen so the resend cooldown timer is cancelled.
    await tester.pumpWidget(const SizedBox());
  });

  test('toE164 normalises Indian and international numbers', () {
    expect(toE164('+91', '98765 43210'), '+919876543210');
    expect(toE164('+91', '09876543210'), '+919876543210');
    expect(toE164('91', '9876543210'), '+919876543210');
    expect(toE164('+91', '12345'), isNull);
    expect(toE164('+91', '+14155550123'), '+14155550123');
    expect(toE164('+1', '4155550123'), '+14155550123');
  });

  test('UserRole sanity for phone sign-up roles', () {
    expect(UserRole.selfRegistrable, contains(UserRole.shopOwner));
  });
}
