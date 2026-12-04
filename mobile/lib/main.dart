import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/api/api_client.dart';
import 'core/config/env.dart';
import 'core/i18n/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/application/auth_controller.dart';
import 'features/auth/data/identity_gateway.dart';
import 'features/auth/data/local_dev_identity.dart';
import 'features/push/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!Env.hasApiBaseUrl) {
    runApp(
      const _ConfigErrorApp(
        'API_BASE_URL is not set.\n\nRun with:\n'
        'flutter run --dart-define=API_BASE_URL=https://<your-backend>',
      ),
    );
    return;
  }

  try {
    // Reads google-services.json / GoogleService-Info.plist added via
    // `flutterfire configure` (see README). Not committed to git.
    await Firebase.initializeApp();
  } catch (e) {
    runApp(
      _ConfigErrorApp(
        'Firebase is not configured for this build.\n\n'
        'Run `flutterfire configure` in mobile/ (see README).\n\n$e',
      ),
    );
    return;
  }
  FirebaseMessaging.onBackgroundMessage(firebaseBackgroundMessageHandler);

  final prefs = await SharedPreferences.getInstance();
  final IdentityGateway firebase = FirebaseIdentityGateway();
  final identity = kDebugMode && Env.devLogin
      ? LocalDevIdentityGateway(firebase, prefs)
      : firebase;

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        identityGatewayProvider.overrideWithValue(identity),
        idTokenGetterProvider.overrideWithValue(identity.idToken),
        pushServiceProvider.overrideWith(
          (ref) => FcmPushService(ref.watch(apiClientProvider)),
        ),
      ],
      child: const DivineApp(),
    ),
  );
}

class _ConfigErrorApp extends StatelessWidget {
  const _ConfigErrorApp(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: Text(message, textAlign: TextAlign.center)),
          ),
        ),
      ),
    );
  }
}
