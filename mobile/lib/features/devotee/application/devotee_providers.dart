import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/json.dart';
import '../../../shared/models.dart';
import '../data/devotee_repository.dart';

/// Search text for the priests tab (location / city / pincode).
class PriestQuery extends Notifier<String> {
  @override
  String build() => '';
  void set(String v) => state = v;
}

final priestQueryProvider = NotifierProvider<PriestQuery, String>(
  PriestQuery.new,
);

final priestsProvider = FutureProvider.autoDispose<List<Priest>>((ref) {
  final q = ref.watch(priestQueryProvider);
  return ref.watch(devoteeRepositoryProvider).priests(location: q);
});

class ProductCategory extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? v) => state = v;
}

final productCategoryProvider =
    NotifierProvider<ProductCategory, String?>(ProductCategory.new);

final productsProvider = FutureProvider.autoDispose<List<Product>>((ref) {
  final cat = ref.watch(productCategoryProvider);
  return ref.watch(devoteeRepositoryProvider).products(category: cat);
});

final productCategoriesProvider = FutureProvider.autoDispose<List<String>>(
  (ref) => ref.watch(devoteeRepositoryProvider).productCategories(),
);

final cartProvider = FutureProvider.autoDispose<Cart>(
  (ref) => ref.watch(devoteeRepositoryProvider).cart(),
);

final astrologersProvider = FutureProvider.autoDispose<List<Astrologer>>(
  (ref) => ref.watch(devoteeRepositoryProvider).astrologers(),
);

final walletProvider = FutureProvider.autoDispose<Wallet>(
  (ref) => ref.watch(devoteeRepositoryProvider).wallet(),
);

final myBookingsProvider = FutureProvider.autoDispose<List<Booking>>(
  (ref) => ref.watch(devoteeRepositoryProvider).myBookings(),
);

final myOrdersProvider = FutureProvider.autoDispose<List<Order>>(
  (ref) => ref.watch(devoteeRepositoryProvider).myOrders(),
);

final classesProvider = FutureProvider.autoDispose<List<VedicClass>>(
  (ref) => ref.watch(devoteeRepositoryProvider).classes(),
);

final myEnrollmentsProvider = FutureProvider.autoDispose<List<Json>>(
  (ref) => ref.watch(devoteeRepositoryProvider).myEnrollments(),
);

final panchangProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.watch(devoteeRepositoryProvider).panchangToday(),
);

final festivalsProvider = FutureProvider.autoDispose<List<Json>>(
  (ref) => ref.watch(devoteeRepositoryProvider).upcomingFestivals(),
);

class ZodiacSign extends Notifier<String> {
  @override
  String build() => 'aries';
  void set(String v) => state = v;
}

final zodiacSignProvider = NotifierProvider<ZodiacSign, String>(
  ZodiacSign.new,
);

final horoscopeProvider = FutureProvider.autoDispose<Json>((ref) {
  final sign = ref.watch(zodiacSignProvider);
  return ref.watch(devoteeRepositoryProvider).dailyHoroscope(sign);
});

final templesProvider = FutureProvider.autoDispose.family<List<Temple>, String>(
  (ref, search) => ref.watch(devoteeRepositoryProvider).temples(search: search),
);

final scripturesProvider = FutureProvider.autoDispose<List<Json>>(
  (ref) => ref.watch(devoteeRepositoryProvider).scriptures(),
);

const zodiacSigns = [
  'aries',
  'taurus',
  'gemini',
  'cancer',
  'leo',
  'virgo',
  'libra',
  'scorpio',
  'sagittarius',
  'capricorn',
  'aquarius',
  'pisces',
];
