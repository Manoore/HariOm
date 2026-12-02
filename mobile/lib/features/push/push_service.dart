import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';

/// Push notifications. The default is a no-op so widget tests (and builds
/// without Firebase config) work; `main.dart` overrides it with
/// [FcmPushService].
final pushServiceProvider = Provider<PushService>((ref) => NoopPushService());

abstract class PushService {
  /// Ask permission, get the FCM token and register it with the backend.
  Future<void> register();

  /// Remove this device's token from the backend (on logout).
  Future<void> unregister();
}

class NoopPushService implements PushService {
  @override
  Future<void> register() async {}
  @override
  Future<void> unregister() async {}
}

const _androidChannel = AndroidNotificationChannel(
  'divine_default',
  'Divine App notifications',
  description: 'Bookings, orders, classes and consultation alerts',
  importance: Importance.high,
);

/// Firebase Cloud Messaging, registering tokens with the same endpoint as
/// `frontend/src/hooks/usePushNotifications.js`:
/// `POST /api/notifications/register-push-token {token}` and
/// `DELETE /api/notifications/push-token {token}`.
class FcmPushService implements PushService {
  FcmPushService(this._api);

  final ApiClient _api;
  final _local = FlutterLocalNotificationsPlugin();
  StreamSubscription<String>? _refreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  String? _token;
  bool _localReady = false;

  Future<void> _initLocal() async {
    if (_localReady) return;
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    if (Platform.isAndroid) {
      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_androidChannel);
    }
    _localReady = true;
  }

  @override
  Future<void> register() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      await _initLocal();
      // Show notifications while the app is in the foreground (iOS).
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // The backend sends with firebase-admin `Message(token=...)`, which
      // needs the classic FCM registration token (not the FID that the newer
      // register()/onRegistered API yields), so keep using getToken().
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (token != null) await _send(token);

      await _refreshSub?.cancel();
      // ignore: deprecated_member_use
      _refreshSub = messaging.onTokenRefresh.listen(_send);

      await _foregroundSub?.cancel();
      _foregroundSub = FirebaseMessaging.onMessage.listen(_showForeground);
    } catch (e) {
      debugPrint('Push registration skipped: $e');
    }
  }

  Future<void> _send(String token) async {
    _token = token;
    await _api.post(
      '/api/notifications/register-push-token',
      body: {'token': token},
    );
  }

  void _showForeground(RemoteMessage m) {
    // iOS shows foreground alerts itself (presentation options above).
    if (!Platform.isAndroid) return;
    final n = m.notification;
    if (n == null) return;
    _local.show(
      id: m.hashCode,
      title: n.title,
      body: n.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannel.id,
          _androidChannel.name,
          channelDescription: _androidChannel.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  @override
  Future<void> unregister() async {
    await _refreshSub?.cancel();
    await _foregroundSub?.cancel();
    // ignore: deprecated_member_use
    final token = _token ?? await FirebaseMessaging.instance.getToken();
    if (token == null) return;
    try {
      await _api.delete(
        '/api/notifications/push-token',
        body: {'token': token},
      );
    } catch (_) {}
    _token = null;
  }
}

/// Must be a top-level function (runs in a background isolate).
@pragma('vm:entry-point')
Future<void> firebaseBackgroundMessageHandler(RemoteMessage message) async {
  // Notification messages are shown by the OS. Data-only messages could be
  // handled here; the backend currently sends notification payloads.
}
