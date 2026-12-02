import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/json.dart';
import '../../../shared/models.dart';

final shopRepositoryProvider = Provider<ShopRepository>(
  (ref) => ShopRepository(ref.watch(apiClientProvider)),
);

/// Shop-owner API (`backend/routes/shop.py`, `orders_new.py`).
class ShopRepository {
  ShopRepository(this._api);
  final ApiClient _api;

  /// `GET /api/shop/dashboard` → `{stats, recent_orders, top_products}`
  Future<Json> dashboard() async =>
      asJson(await _api.get('/api/shop/dashboard'));

  /// `GET /api/shop/my-products`
  Future<List<Product>> products() async {
    final data = await _api.get('/api/shop/my-products');
    final list = data is Map ? data['products'] : data;
    return asJsonList(list).map(Product.fromJson).toList();
  }

  /// `POST /api/shop/products` (ProductCreate model)
  Future<void> addProduct({
    required String name,
    required String description,
    required double price,
    required String category,
    required int stock,
    List<String> images = const [],
  }) =>
      _api.post(
        '/api/shop/products',
        body: {
          'name': name,
          'description': description,
          'price': price,
          'category': category,
          'stock': stock,
          'images': images,
        },
      );

  /// `PUT /api/shop/products/{id}`
  Future<void> updateProduct(String id, Json fields) =>
      _api.put('/api/shop/products/$id', body: fields);

  /// `PUT /api/shop/products/{id}/stock {stock}`
  Future<void> updateStock(String id, int stock) =>
      _api.put('/api/shop/products/$id/stock', body: {'stock': stock});

  /// `DELETE /api/shop/products/{id}`
  Future<void> deleteProduct(String id) =>
      _api.delete('/api/shop/products/$id');

  /// `GET /api/shop/orders`
  Future<List<Order>> orders() async {
    final data = await _api.get('/api/shop/orders');
    return asJsonList(asJson(data)['orders']).map(Order.fromJson).toList();
  }

  /// `PUT /api/orders/{id}/status {status, tracking_link?}`
  Future<void> setOrderStatus(
    String orderId,
    String status, {
    String? trackingLink,
  }) =>
      _api.put(
        '/api/orders/$orderId/status',
        body: {
          'status': status,
          if (trackingLink != null && trackingLink.isNotEmpty)
            'tracking_link': trackingLink,
        },
      );

  /// `GET /api/shop/earnings`
  Future<Json> earnings() async =>
      asJson(await _api.get('/api/shop/earnings'));

  /// `GET /api/shop/profile`
  Future<Json> profile() async => asJson(await _api.get('/api/shop/profile'));

  /// `PUT /api/shop/profile`
  Future<void> updateProfile(Json body) =>
      _api.put('/api/shop/profile', body: body);
}
