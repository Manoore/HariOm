import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/json.dart';

final astrologerRepositoryProvider = Provider<AstrologerRepository>(
  (ref) => AstrologerRepository(ref.watch(apiClientProvider)),
);

/// Response of `POST /api/consultation/start`.
class ConsultationSession {
  const ConsultationSession({
    required this.callId,
    required this.roomId,
    required this.userToken,
    required this.ratePerMinute,
    required this.balance,
    required this.freeMinutes,
  });

  final String callId;
  final String roomId;
  final String userToken;
  final double ratePerMinute;
  final double balance;
  final int freeMinutes;

  factory ConsultationSession.fromJson(Json j) => ConsultationSession(
        callId: str(j['call_id']),
        roomId: str(j['room_id']),
        userToken: str(j['user_token']),
        ratePerMinute: dbl(j['rate_per_minute']),
        balance: dbl(j['user_balance']),
        freeMinutes: integer(j['free_minutes']),
      );
}

/// Ringing/active call for an astrologer (`GET /api/astrologer/incoming-calls`).
class IncomingCall {
  const IncomingCall({
    required this.callId,
    required this.callerName,
    required this.status,
    this.token,
    this.ratePerMinute = 0,
  });

  final String callId;
  final String callerName;
  final String status;
  final String? token;
  final double ratePerMinute;

  factory IncomingCall.fromJson(Json j) => IncomingCall(
        callId: str(j['call_id']),
        callerName: str(j['caller_name'], 'Devotee'),
        status: str(j['status']),
        token: strOrNull(j['astrologer_token']),
        ratePerMinute: dbl(j['rate_per_minute']),
      );
}

/// Consultation + astrologer dashboard API
/// (`backend/routes/consultation.py`, `backend/video_consultation.py`).
class AstrologerRepository {
  AstrologerRepository(this._api);
  final ApiClient _api;

  // ------------------------------------------------- devotee side

  /// `POST /api/consultation/start {astrologer_user_id}`
  Future<ConsultationSession> startConsultation(String astrologerUserId) async =>
      ConsultationSession.fromJson(
        asJson(
          await _api.post(
            '/api/consultation/start',
            body: {'astrologer_user_id': astrologerUserId},
          ),
        ),
      );

  /// `POST /api/consultation/{id}/process-minute` → `{status, balance,
  /// minutes_left, ...}`; status is `ok`, `low_balance`,
  /// `insufficient_balance` or `call_not_active`.
  Future<Json> processMinute(String callId) async =>
      asJson(await _api.post('/api/consultation/$callId/process-minute'));

  /// `POST /api/consultation/{id}/end {reason}`
  Future<Json> endConsultation(String callId, String reason) async => asJson(
        await _api.post(
          '/api/consultation/$callId/end',
          body: {'reason': reason},
        ),
      );

  /// `GET /api/consultation/history`
  Future<List<Json>> history() async =>
      asJsonList(asJson(await _api.get('/api/consultation/history'))['calls']);

  // ---------------------------------------------- astrologer side

  /// `GET /api/astrologer/dashboard` → `{profile, stats}`
  Future<Json> dashboard() async =>
      asJson(await _api.get('/api/astrologer/dashboard'));

  /// `GET /api/astrologer/profile`
  Future<Json> profile() async =>
      asJson(await _api.get('/api/astrologer/profile'));

  /// `PUT /api/astrologer/profile` — allowed: rate_per_minute,
  /// specializations, experience_years, languages, is_available.
  Future<Json> updateProfile(Json body) async =>
      asJson(await _api.put('/api/astrologer/profile', body: body));

  /// `PUT /api/astrologer/availability {is_available}`
  Future<bool> setAvailability(bool available) async {
    final data = asJson(
      await _api.put(
        '/api/astrologer/availability',
        body: {'is_available': available},
      ),
    );
    return boolean(data['is_available'], available);
  }

  /// `GET /api/astrologer/incoming-calls`
  Future<List<IncomingCall>> incomingCalls() async {
    final data = await _api.get('/api/astrologer/incoming-calls');
    return asJsonList(asJson(data)['calls'])
        .map(IncomingCall.fromJson)
        .toList();
  }

  /// `GET /api/astrologer/calls`
  Future<List<Json>> calls() async =>
      asJsonList(asJson(await _api.get('/api/astrologer/calls'))['calls']);

  /// `GET /api/astrologer/earnings?period=day|week|month`
  Future<Json> earnings(String period) async => asJson(
        await _api.get('/api/astrologer/earnings', query: {'period': period}),
      );
}
