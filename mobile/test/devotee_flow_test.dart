import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hariom_app/features/devotee/presentation/booking_screen.dart';
import 'package:hariom_app/features/devotee/presentation/devotee_home.dart';
import 'package:hariom_app/shared/models.dart';

import 'helpers/fake_backend.dart';

void main() {
  testWidgets('priests tab lists priests from /api/priests', (tester) async {
    final backend = FakeBackend()
      ..on('GET', '/api/priests', (_) => {
            'priests': [
              {
                'id': 'p1',
                'user_id': 'u2',
                'user_name': 'Pandit Ravi Shastri',
                'specializations': ['Satyanarayan Puja'],
                'experience_years': 12,
                'rating': 4.8,
                'is_verified': true,
                'city': 'Varanasi',
                'services': [
                  {'id': 's1', 'name': 'Satyanarayan Puja', 'price': 2100},
                ],
              },
            ],
            'total': 1,
          });

    await pumpScreen(tester, const PriestsTab(), backend);

    expect(find.text('Pandit Ravi Shastri'), findsOneWidget);
    expect(find.textContaining('Varanasi'), findsOneWidget);
    expect(find.text('₹2,100'), findsOneWidget);
  });

  testWidgets(
    'booking a puja creates the booking, pays with Razorpay and confirms '
    'the payment with the backend',
    (tester) async {
      final payments = FakePaymentGateway();
      final backend = FakeBackend()
        ..on('GET', '/api/priests/p1/available-slots', (_) => {
              'slots': [
                {'start': '10:00', 'end': '11:00'},
                {'start': '11:00', 'end': '12:00'},
              ],
            })
        ..on('POST', '/api/bookings', (_) => {
              'booking_id': 'b42',
              'requires_payment': true,
              'price': 2100,
              'price_breakdown': {'total': 2478},
              'razorpay_order_id': 'order_RZP1',
              'razorpay_key': 'rzp_test_key',
            })
        ..on('POST', '/api/bookings/b42/confirm-payment', (_) => {
              'message': 'Payment verified. Booking confirmed!',
            });

      const priest = Priest(id: 'p1', userId: 'u2', name: 'Pandit Ravi');
      const service = PriestService(
        id: 's1',
        name: 'Satyanarayan Puja',
        price: 2100,
      );
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const BookingScreen(
              args: BookingArgs(priest: priest, service: service),
            ),
          ),
          GoRoute(
            path: '/devotee/bookings',
            builder: (_, _) => const Scaffold(body: Text('MY BOOKINGS')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: testOverrides(backend, payments: payments),
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('10:00 – 11:00'));
      await tester.pump();
      await tester.ensureVisible(find.text('Confirm & Pay'));
      await tester.tap(find.text('Confirm & Pay'));
      await tester.pumpAndSettle();

      final create = backend.sent('POST', '/api/bookings').single;
      expect(create.body['priest_id'], 'p1');
      expect(create.body['service_name'], 'Satyanarayan Puja');
      expect(create.body['slot_start'], '10:00');
      expect(create.body['booking_type'], 'online');

      final checkout = payments.checkouts.single;
      expect(checkout.orderId, 'order_RZP1');
      expect(checkout.key, 'rzp_test_key');
      expect(checkout.amountPaise, 247800);

      final confirm =
          backend.sent('POST', '/api/bookings/b42/confirm-payment').single;
      expect(confirm.body, {'payment_id': 'pay_TEST123'});

      expect(find.text('Booking confirmed'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('MY BOOKINGS'), findsOneWidget);
    },
  );
}
