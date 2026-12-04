import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hariom_app/features/admin/presentation/admin_home.dart';
import 'package:hariom_app/features/astrologer/presentation/astrologer_home.dart';
import 'package:hariom_app/features/auth/domain/app_user.dart';
import 'package:hariom_app/features/priest/presentation/priest_home.dart';
import 'package:hariom_app/features/shop_owner/presentation/shop_home.dart';

import 'helpers/fake_backend.dart';

void main() {
  testWidgets('priest accepts a pending booking', (tester) async {
    var status = 'pending';
    final backend = FakeBackend()
      ..on('GET', '/api/priest/bookings', (_) => {
            'bookings': [
              {
                'id': 'b1',
                'user_name': 'Anita',
                'user_phone': '9999999999',
                'service_name': 'Griha Pravesh',
                'price': 5100,
                'booking_date': '2026-12-05T10:00:00',
                'booking_type': 'home_visit',
                'status': status,
                'slot_start': '10:00',
                'address': 'MG Road, Pune',
              },
            ],
          })
      ..on('PUT', '/api/bookings/b1/status', (req) {
        status = req.query['status'] as String;
        return {'message': 'Booking status updated'};
      });

    await pumpScreen(
      tester,
      const PriestBookingsTab(),
      backend,
      role: UserRole.priest,
    );

    expect(find.text('Griha Pravesh'), findsOneWidget);
    expect(find.textContaining('Anita'), findsOneWidget);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();

    final put = backend.sent('PUT', '/api/bookings/b1/status').single;
    expect(put.query['status'], 'confirmed');
    // List refreshed with the new status.
    expect(find.text('Mark completed'), findsOneWidget);
  });

  testWidgets('astrologer goes online', (tester) async {
    final backend = FakeBackend()
      ..on('GET', '/api/astrologer/dashboard', (_) => {
            'profile': {'is_available': false, 'approval_status': 'approved'},
            'stats': {'today_calls': 2, 'today_earnings': 340},
          })
      ..on('GET', '/api/astrologer/incoming-calls', (_) => {'calls': []})
      ..on('PUT', '/api/astrologer/availability', (req) => {
            'is_available': req.body['is_available'],
          });

    await pumpScreen(
      tester,
      const AstrologerOverviewTab(pollEvery: Duration(hours: 1)),
      backend,
      role: UserRole.astrologer,
    );

    expect(find.text('Offline'), findsOneWidget);
    await tester.tap(find.byKey(const Key('availability_switch')));
    await tester.pumpAndSettle();

    final put = backend.sent('PUT', '/api/astrologer/availability').single;
    expect(put.body, {'is_available': true});
    expect(find.text('Online'), findsOneWidget);

    // Dispose to cancel the polling timer.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shop owner moves an order to accepted', (tester) async {
    var status = 'paid';
    final backend = FakeBackend()
      ..on('GET', '/api/shop/orders', (_) => {
            'orders': [
              {
                'id': 'o1',
                'order_number': 'AB12CD34',
                'customer_name': 'Ramesh',
                'customer_phone': '98xxxx',
                'items': [
                  {'name': 'Brass Diya', 'quantity': 2},
                ],
                'shop_total': 798,
                'status': status,
                'payment_status': 'paid',
                'shipping_address': 'Jayanagar',
                'created_at': '2026-11-20T08:00:00',
              },
            ],
          })
      ..on('PUT', '/api/orders/o1/status', (req) {
        status = req.body['status'] as String;
        return {'message': 'Order status updated'};
      });

    await pumpScreen(
      tester,
      const ShopOrdersTab(),
      backend,
      role: UserRole.shopOwner,
    );

    expect(find.textContaining('Brass Diya × 2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('shop_order_o1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accepted'));
    await tester.pumpAndSettle();

    final put = backend.sent('PUT', '/api/orders/o1/status').single;
    expect(put.body, {'status': 'accepted'});
    expect(find.text('Accepted'), findsOneWidget); // status chip refreshed
  });

  testWidgets('admin approves a pending priest', (tester) async {
    var pending = true;
    final backend = FakeBackend()
      ..on('GET', '/api/admin/pending-approvals', (_) => {
            'priests': [
              if (pending)
                {
                  'id': 'pr1',
                  'user_id': 'u5',
                  'name': 'Acharya Vinod',
                  'email': 'vinod@example.com',
                  'specializations': ['Vedic rituals'],
                },
            ],
            'astrologers': <dynamic>[],
            'shops': <dynamic>[],
          })
      ..on('PUT', '/api/admin/approve/priest/pr1', (_) {
        pending = false;
        return {'message': 'Approved'};
      });

    await pumpScreen(
      tester,
      const ApprovalsTab(),
      backend,
      role: UserRole.admin,
    );

    expect(find.text('Acharya Vinod'), findsOneWidget);
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();

    expect(backend.sent('PUT', '/api/admin/approve/priest/pr1'), hasLength(1));
    expect(find.text('No providers waiting for approval.'), findsOneWidget);
  });
}
