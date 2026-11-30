import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/i18n/app_strings.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class DivineApp extends ConsumerWidget {
  const DivineApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final code = ref.watch(languageProvider);
    final strings = ref.watch(appStringsProvider).value ?? AppStrings.empty;

    return AppStringsScope(
      strings: strings,
      child: MaterialApp.router(
        title: 'Divine App',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        routerConfig: router,
        locale: materialLocaleFor(code),
        supportedLocales: [
          for (final l in supportedLanguages)
            if (l.code != 'sa') Locale(l.code),
        ],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ),
    );
  }
}
