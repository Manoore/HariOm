import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/json.dart';
import '../../../core/utils/format.dart';
import '../../../shared/models.dart';

final devoteeRepositoryProvider = Provider<DevoteeRepository>(
  (ref) => DevoteeRepository(ref.watch(apiClientProvider)),
);

/// Server response for a payment-gated action (booking, class, wallet,
/// shop checkout). `razorpayKey`/`orderId` are null when no payment is due.
class PaymentIntent {
  const PaymentIntent({
    required this.referenceId,
    required this.requiresPayment,
    this.razorpayKey,
    this.razorpayOrderId,
    this.amount = 0,
    this.breakdown = const {},
    this.orderNumber,
  });

  /// Booking id / class id / shop order id.
  final String referenceId;
  final bool requiresPayment;
  final String? razorpayKey;
  final String? razorpayOrderId;

  /// Rupees.
  final double amount;
  final Json breakdown;
  final String? orderNumber;

  int get amountPaise => (amount * 100).round();
}

/// Devotee-side API calls. Each method notes the backend route it uses.
class DevoteeRepository {
  DevoteeRepository(this._api);
  final ApiClient _api;

  // ----------------------------------------------------------- priests

  /// `GET /api/priests`
  Future<List<Priest>> priests({String? location, String? pujaType}) async {
    final data = await _api.get(
      '/api/priests',
      query: {'location': location, 'puja_type': pujaType},
    );
    return asJsonList(asJson(data)['priests']).map(Priest.fromJson).toList();
  }

  /// `GET /api/priests/{id}`
  Future<Priest> priest(String id) async =>
      Priest.fromJson(asJson(await _api.get('/api/priests/$id')));

  /// `GET /api/priests/{id}/available-slots?date=YYYY-MM-DD`
  Future<List<TimeSlot>> slots(String priestId, DateTime day) async {
    final data = await _api.get(
      '/api/priests/$priestId/available-slots',
      query: {'date': apiDate(day)},
    );
    return asJsonList(asJson(data)['slots']).map(TimeSlot.fromJson).toList();
  }

  /// `POST /api/bookings` — creates a pending booking and (for paid
  /// services) a Razorpay order.
  Future<PaymentIntent> createBooking({
    required String priestId,
    required String serviceName,
    required DateTime day,
    required TimeSlot slot,
    required String bookingType,
    String? address,
    String? notes,
  }) async {
    final parts = slot.start.split(':');
    final when = DateTime(
      day.year,
      day.month,
      day.day,
      int.parse(parts[0]),
      int.parse(parts.length > 1 ? parts[1] : '0'),
    );
    final data = asJson(
      await _api.post(
        '/api/bookings',
        body: {
          'priest_id': priestId,
          'service_name': serviceName,
          // Naive local time, like the web's slot picker.
          'booking_date': when.toIso8601String(),
          'booking_type': bookingType,
          'slot_start': slot.start,
          'slot_end': slot.end,
          if (address != null && address.isNotEmpty) 'address': address,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      ),
    );
    final breakdown = asJson(data['price_breakdown']);
    return PaymentIntent(
      referenceId: str(data['booking_id']),
      requiresPayment: boolean(data['requires_payment']),
      razorpayKey: strOrNull(data['razorpay_key']),
      razorpayOrderId: strOrNull(data['razorpay_order_id']),
      amount: dbl(breakdown['total'] ?? data['price']),
      breakdown: breakdown,
    );
  }

  /// `POST /api/bookings/{id}/confirm-payment {payment_id}`
  Future<void> confirmBookingPayment(String bookingId, String paymentId) =>
      _api.post(
        '/api/bookings/$bookingId/confirm-payment',
        body: {'payment_id': paymentId},
      );

  /// `GET /api/bookings`
  Future<List<Booking>> myBookings() async {
    final data = await _api.get('/api/bookings');
    return asJsonList(asJson(data)['bookings']).map(Booking.fromJson).toList();
  }

  /// `GET /api/bookings/{id}/cancellation-preview`
  Future<Json> cancellationPreview(String bookingId) async =>
      asJson(await _api.get('/api/bookings/$bookingId/cancellation-preview'));

  /// `POST /api/bookings/{id}/cancel`
  Future<void> cancelBooking(String bookingId, {String? reason}) => _api.post(
        '/api/bookings/$bookingId/cancel',
        body: {'reason': ?reason},
      );

  /// `POST /api/bookings/{id}/review`
  Future<void> reviewBooking(String bookingId, int rating, String comment) =>
      _api.post(
        '/api/bookings/$bookingId/review',
        body: {'rating': rating, 'review_text': comment},
      );

  // ------------------------------------------------------------- shop

  /// `GET /api/products`
  Future<List<Product>> products({String? category, String? search}) async {
    final data = await _api.get(
      '/api/products',
      query: {'category': category, 'search': search},
    );
    return asJsonList(asJson(data)['products']).map(Product.fromJson).toList();
  }

  /// `GET /api/product-categories`
  Future<List<String>> productCategories() async {
    final data = await _api.get('/api/product-categories');
    final list = data is Map ? data['categories'] : data;
    if (list is List) {
      return list
          .map((e) => e is Map ? str(e['name'] ?? e['id']) : str(e))
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return const [];
  }

  /// `GET /api/cart`
  Future<Cart> cart() async => Cart.fromJson(asJson(await _api.get('/api/cart')));

  /// `POST /api/cart/add`
  Future<void> addToCart(String productId, {int quantity = 1}) => _api.post(
        '/api/cart/add',
        body: {'product_id': productId, 'quantity': quantity},
      );

  /// `PUT /api/cart/update` (quantity 0 removes the item)
  Future<void> updateCart(String productId, int quantity) => _api.put(
        '/api/cart/update',
        body: {'product_id': productId, 'quantity': quantity},
      );

  /// `GET /api/checkout/fees-taxes`
  Future<Json> feesAndTaxes() async =>
      asJson(await _api.get('/api/checkout/fees-taxes'));

  /// `POST /api/checkout` — creates the order and its Razorpay order.
  Future<PaymentIntent> checkout({
    required String name,
    required String phone,
    required String address,
    required String city,
    String? notes,
  }) async {
    final data = asJson(
      await _api.post(
        '/api/checkout',
        body: {
          'shipping_name': name,
          'shipping_phone': phone,
          'shipping_address': address,
          'shipping_city': city,
          'payment_method': 'razorpay',
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      ),
    );
    return PaymentIntent(
      referenceId: str(data['order_id']),
      requiresPayment: true,
      razorpayKey: strOrNull(data['razorpay_key_id']),
      razorpayOrderId: strOrNull(data['razorpay_order_id']),
      amount: dbl(data['total']),
      orderNumber: strOrNull(data['order_number']),
    );
  }

  /// `POST /api/razorpay/verify`
  Future<void> verifyOrderPayment({
    required String orderId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) =>
      _api.post(
        '/api/razorpay/verify',
        body: {
          'order_id': orderId,
          'razorpay_order_id': razorpayOrderId,
          'razorpay_payment_id': razorpayPaymentId,
          'razorpay_signature': razorpaySignature,
        },
      );

  /// `GET /api/orders`
  Future<List<Order>> myOrders() async {
    final data = await _api.get('/api/orders');
    return asJsonList(asJson(data)['orders']).map(Order.fromJson).toList();
  }

  // -------------------------------------------------------- astrology

  /// `GET /api/astrologers/available`
  Future<List<Astrologer>> astrologers() async {
    final data = await _api.get('/api/astrologers/available');
    return asJsonList(asJson(data)['astrologers'])
        .map(Astrologer.fromJson)
        .toList();
  }

  /// `GET /api/wallet`
  Future<Wallet> wallet() async =>
      Wallet.fromJson(asJson(await _api.get('/api/wallet')));

  /// `GET /api/consultation/settings`
  Future<Json> consultationSettings() async =>
      asJson(await _api.get('/api/consultation/settings'));

  /// `POST /api/wallet/create-recharge-intent {amount}`
  Future<PaymentIntent> createRecharge(double amount) async {
    final data = asJson(
      await _api.post(
        '/api/wallet/create-recharge-intent',
        body: {'amount': amount},
      ),
    );
    return PaymentIntent(
      referenceId: str(data['razorpay_order_id']),
      requiresPayment: true,
      razorpayKey: strOrNull(data['razorpay_key']),
      razorpayOrderId: strOrNull(data['razorpay_order_id']),
      amount: dbl(data['amount'], amount),
    );
  }

  /// `POST /api/wallet/recharge {amount, payment_id}`
  Future<void> confirmRecharge(double amount, String paymentId) => _api.post(
        '/api/wallet/recharge',
        body: {'amount': amount, 'payment_id': paymentId},
      );

  /// `GET /api/my-transactions`
  Future<Json> transactions() async =>
      asJson(await _api.get('/api/my-transactions'));

  /// `GET /api/horoscope/daily/{sign}?lang=`
  Future<Json> dailyHoroscope(String sign, {String lang = 'en'}) async =>
      asJson(
        await _api.get(
          '/api/horoscope/daily/${sign.toLowerCase()}',
          query: {'lang': lang},
        ),
      );

  /// `GET /api/panchang/today`
  Future<Json> panchangToday() async =>
      asJson(await _api.get('/api/panchang/today'));

  /// `GET /api/festivals/upcoming`
  Future<List<Json>> upcomingFestivals() async {
    final data = await _api.get('/api/festivals/upcoming');
    return asJsonList(data is Map ? data['festivals'] : data);
  }

  // ---------------------------------------------------------- classes

  /// `GET /api/classes`
  Future<List<VedicClass>> classes() async {
    final data = await _api.get('/api/classes');
    return asJsonList(asJson(data)['classes'])
        .map(VedicClass.fromJson)
        .toList();
  }

  /// `GET /api/my-enrollments`
  Future<List<Json>> myEnrollments() async {
    final data = await _api.get('/api/my-enrollments');
    return asJsonList(data is Map ? data['enrollments'] : data);
  }

  /// `POST /api/classes/{id}/enroll` — enrols free classes directly, or
  /// returns a Razorpay order for paid ones.
  Future<PaymentIntent> enroll(String classId) async {
    final data = asJson(await _api.post('/api/classes/$classId/enroll'));
    final breakdown = asJson(data['price_breakdown']);
    return PaymentIntent(
      referenceId: classId,
      requiresPayment: boolean(data['requires_payment']),
      razorpayKey: strOrNull(data['razorpay_key']),
      razorpayOrderId: strOrNull(data['razorpay_order_id']),
      amount: dbl(breakdown['total'] ?? data['price']),
      breakdown: breakdown,
    );
  }

  /// Second call to `POST /api/classes/{id}/enroll` after payment.
  Future<void> confirmEnrollment(String classId, String paymentId) => _api.post(
        '/api/classes/$classId/enroll',
        body: {'payment_confirmed': true, 'payment_id': paymentId},
      );

  /// Student 100ms token for a paid class. NOTE: the backend helper
  /// `class_rooms.get_student_token` exists but no route exposes it yet; see
  /// README "Backend changes needed". Expected: `GET
  /// /api/classes/{id}/join-token` → `{room_id, token, class_title}`.
  Future<Json> classJoinToken(String classId) async =>
      asJson(await _api.get('/api/classes/$classId/join-token'));

  // ---------------------------------------------------------- content

  /// `GET /api/temples/list`
  Future<List<Temple>> temples({
    String? search,
    String? state,
    String? deity,
    int page = 1,
  }) async {
    final data = await _api.get(
      '/api/temples/list',
      query: {
        'search': search == null || search.isEmpty ? null : search,
        'state': state,
        'deity': deity,
        'page': page,
        'limit': 50,
      },
    );
    return asJsonList(asJson(data)['temples']).map(Temple.fromJson).toList();
  }

  /// `GET /api/temples/{id}`
  Future<Temple> temple(String id) async => Temple.fromJson(
    asJson(asJson(await _api.get('/api/temples/$id'))['temple']),
  );

  /// `GET /api/temples/states`
  Future<List<NamedCount>> templeStates() async => asJsonList(
    asJson(await _api.get('/api/temples/states'))['states'],
  ).map(NamedCount.fromJson).where((s) => s.name.isNotEmpty).toList();

  /// `GET /api/temples/deities`
  Future<List<NamedCount>> templeDeities() async => asJsonList(
    asJson(await _api.get('/api/temples/deities'))['deities'],
  ).map(NamedCount.fromJson).where((s) => s.name.isNotEmpty).toList();

  /// `GET /api/temples/stats`
  Future<Json> templeStats() async =>
      asJson(await _api.get('/api/temples/stats'));

  /// `GET /api/scriptures`
  Future<List<Scripture>> scriptures() async {
    final data = await _api.get('/api/scriptures');
    return asJsonList(
      data is Map ? data['data'] : data,
    ).map(Scripture.fromJson).toList();
  }

  /// `GET /api/scriptures/{id}` — metadata plus its sections.
  Future<Scripture> scripture(String id) async => Scripture.fromJson(
    asJson(asJson(await _api.get('/api/scriptures/$id'))['data']),
  );

  /// `GET /api/scriptures/{id}/sections/{n}?skip&limit`
  Future<VersePage> scriptureSection(
    String id,
    int section, {
    int skip = 0,
    int limit = 30,
  }) async {
    final d = asJson(
      asJson(
        await _api.get(
          '/api/scriptures/$id/sections/$section',
          query: {'skip': skip, 'limit': limit},
        ),
      )['data'],
    );
    return VersePage(
      verses: asJsonList(d['verses']).map(Verse.fromJson).toList(),
      total: integer(d['total']),
      hasMore: boolean(d['has_more']),
    );
  }

  /// `GET /api/scriptures/{id}/search?q=`
  Future<List<Verse>> searchScripture(String id, String q) async {
    final d = asJson(
      asJson(
        await _api.get('/api/scriptures/$id/search', query: {'q': q}),
      )['data'],
    );
    return asJsonList(d['results']).map(Verse.fromJson).toList();
  }

  /// `GET /api/scriptures/verse/random` — null when no verses are loaded.
  Future<Verse?> randomVerse() async {
    final d = asJson(await _api.get('/api/scriptures/verse/random'))['data'];
    return d is Map ? Verse.fromJson(asJson(d)) : null;
  }

  /// `POST /api/translate` → translated text.
  Future<String> translate(String text, String targetLang) async {
    final d = asJson(
      await _api.post(
        '/api/translate',
        body: {
          'text': text.length > 1500 ? text.substring(0, 1500) : text,
          'target_language': targetLang,
        },
      ),
    );
    return str(d['translated'] ?? d['translated_text']);
  }
}
