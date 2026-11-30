import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/json.dart';
import '../../../shared/models.dart';

final priestRepositoryProvider = Provider<PriestRepository>(
  (ref) => PriestRepository(ref.watch(apiClientProvider)),
);

/// Priest dashboard API (`backend/routes/priest_dashboard.py`,
/// `bookings_new.py`, `classes.py`).
class PriestRepository {
  PriestRepository(this._api);
  final ApiClient _api;

  /// `GET /api/priest/analytics` → `{stats, recent_bookings}`
  Future<Json> analytics() async =>
      asJson(await _api.get('/api/priest/analytics'));

  /// `GET /api/priest/bookings`
  Future<List<Booking>> bookings() async {
    final data = await _api.get('/api/priest/bookings');
    return asJsonList(asJson(data)['bookings']).map(Booking.fromJson).toList();
  }

  /// `PUT /api/bookings/{id}/status?status=` (status is a query parameter
  /// in the FastAPI signature).
  Future<void> setBookingStatus(String bookingId, String status) => _api.put(
        '/api/bookings/$bookingId/status',
        query: {'status': status},
      );

  /// `GET /api/priest/services`
  Future<List<PriestService>> services() async {
    final data = await _api.get('/api/priest/services');
    final list = data is Map ? data['services'] : data;
    return asJsonList(list).map(PriestService.fromJson).toList();
  }

  /// `POST /api/priest/services`
  Future<void> addService(PriestService s) =>
      _api.post('/api/priest/services', body: s.toJson());

  /// `PUT /api/priest/services/{id}`
  Future<void> updateService(String id, PriestService s) =>
      _api.put('/api/priest/services/$id', body: s.toJson());

  /// `DELETE /api/priest/services/{id}`
  Future<void> deleteService(String id) =>
      _api.delete('/api/priest/services/$id');

  /// `GET /api/priest/availability`
  Future<Json> availability() async =>
      asJson(await _api.get('/api/priest/availability'));

  /// `POST /api/priest/availability`
  Future<void> saveAvailability(Json body) =>
      _api.post('/api/priest/availability', body: body);

  /// `GET /api/priest/classes` (classes.py variant with enrolment counts)
  Future<List<VedicClass>> classes() async {
    final data = await _api.get('/api/priest/classes');
    return asJsonList(asJson(data)['classes'])
        .map(VedicClass.fromJson)
        .toList();
  }

  /// `POST /api/priest/classes`
  Future<void> createClass(Json body) =>
      _api.post('/api/priest/classes', body: body);

  /// `DELETE /api/priest/classes/{id}`
  Future<void> deleteClass(String id) =>
      _api.delete('/api/priest/classes/$id');

  /// Host 100ms token for a paid class. The web calls this route, but it is
  /// not mounted on the backend yet (`class_rooms.create_class_room` exists);
  /// see README "Backend changes needed". Expected response:
  /// `{room_id, priest_token}`.
  Future<Json> createClassRoom(String classId) async =>
      asJson(await _api.post('/api/priest/classes/$classId/create-room'));

  /// `GET /api/priest/earnings`
  Future<Json> earnings() async =>
      asJson(await _api.get('/api/priest/earnings'));

  /// `GET /api/priest/profile`
  Future<Json> profile() async =>
      asJson(await _api.get('/api/priest/profile'));

  /// `PUT /api/priest/profile`
  Future<void> updateProfile(Json body) =>
      _api.put('/api/priest/profile', body: body);
}
