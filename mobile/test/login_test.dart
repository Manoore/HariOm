import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hariom_app/app.dart';

import 'helpers/fake_backend.dart';

void main() {
  late FakeBackend backend;
  late FakeIdentityGateway identity;

  setUp(() {
    backend = FakeBackend();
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

  testWidgets('signed-out users land on the login screen', (tester) async {
    await pumpApp(tester);
    expect(find.byKey(const Key('email_field')), findsOneWidget);
    expect(find.byKey(const Key('password_field')), findsOneWidget);
    expect(find.byKey(const Key('google_button')), findsOneWidget);
  });

  testWidgets('validates empty email and password', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('Please enter your email'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);
    expect(identity.calls, isEmpty);
  });

  testWidgets(
    'email login syncs with the backend using the Firebase ID token and '
    'routes to the dashboard for the user role',
    (tester) async {
      backend.on(
        'POST',
        '/api/auth/firebase-sync',
        (_) => {'user': userJson('priest', name: 'Pandit Sharma')},
      );
      backend.on('GET', '/api/priest/analytics', (_) => {
            'stats': {'pending_bookings': 3, 'total_earnings': 5100},
            'recent_bookings': <dynamic>[],
          });
      backend.on('GET', '/api/notifications/unread-count', (_) => {
            'unread_count': 0,
          });

      await pumpApp(tester);
      await tester.enterText(
        find.byKey(const Key('email_field')),
        'pandit@example.com',
      );
      await tester.enterText(find.byKey(const Key('password_field')), 'secret1');
      await tester.tap(find.byKey(const Key('submit_button')));
      await tester.pumpAndSettle();

      expect(identity.calls, ['email:pandit@example.com']);

      final sync = backend.sent('POST', '/api/auth/firebase-sync').single;
      expect(sync.body['firebase_uid'], 'fb-uid-1');
      expect(sync.body['email'], 'pandit@example.com');
      expect(sync.headers['Authorization'], 'Bearer firebase-id-token');

      // Priest role → priest dashboard.
      expect(find.text('Priest Dashboard'), findsOneWidget);
      expect(find.text('Pending bookings'), findsOneWidget);
      expect(find.text('3'), findsWidgets);
    },
  );

  testWidgets('register syncs the new user with the selected role', (
    tester,
  ) async {
    backend.on('POST', '/api/auth/firebase-sync', (req) => {
          'user': userJson(req.body['role'] as String? ?? 'devotee'),
        });
    backend.on('PUT', '/api/users/profile', (_) => {'message': 'ok'});
    backend.on('GET', '/api/shop/dashboard', (_) => {
          'stats': <String, dynamic>{},
          'recent_orders': <dynamic>[],
        });

    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('toggle_mode')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('role_shop_owner')));
    await tester.enterText(find.byKey(const Key('name_field')), 'Ganesh Stores');
    await tester.enterText(
      find.byKey(const Key('email_field')),
      'shop@example.com',
    );
    await tester.enterText(find.byKey(const Key('password_field')), 'secret1');
    await tester.ensureVisible(find.byKey(const Key('submit_button')));
    await tester.tap(find.byKey(const Key('submit_button')));
    await tester.pumpAndSettle();

    expect(identity.calls, ['register:shop@example.com:Ganesh Stores']);
    final sync = backend.sent('POST', '/api/auth/firebase-sync').single;
    expect(sync.body['role'], 'shop_owner');
    expect(sync.body['name'], 'Ganesh Stores');
    expect(sync.body['firebase_uid'], 'fb-uid-2');
    // No phone typed → no profile update.
    expect(backend.sent('PUT', '/api/users/profile'), isEmpty);
    expect(find.text('My Shop'), findsOneWidget);
  });

  testWidgets('backend sync failure shows an error and signs out', (
    tester,
  ) async {
    backend.on(
      'POST',
      '/api/auth/firebase-sync',
      (_) => const ApiError(403, 'Account is deactivated'),
    );
    await pumpApp(tester);
    await tester.enterText(find.byKey(const Key('email_field')), 'x@example.com');
    await tester.enterText(find.byKey(const Key('password_field')), 'secret1');
    await tester.tap(find.byKey(const Key('submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Account is deactivated'), findsOneWidget);
    expect(identity.calls, contains('signOut'));
    expect(find.byKey(const Key('email_field')), findsOneWidget);
  });
}
