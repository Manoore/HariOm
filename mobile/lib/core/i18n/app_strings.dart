import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The same 10 languages as `frontend/src/i18n/index.js`. The JSON files in
/// `assets/i18n/` are verbatim copies of `frontend/src/i18n/locales/*.json`,
/// so translators keep working in one place: re-copy after edits
/// (see README "Translations").
class AppLanguage {
  const AppLanguage(this.code, this.name, this.nativeName);
  final String code;
  final String name;
  final String nativeName;
}

const supportedLanguages = <AppLanguage>[
  AppLanguage('en', 'English', 'English'),
  AppLanguage('hi', 'Hindi', 'हिन्दी'),
  AppLanguage('bn', 'Bengali', 'বাংলা'),
  AppLanguage('mr', 'Marathi', 'मराठी'),
  AppLanguage('gu', 'Gujarati', 'ગુજરાતી'),
  AppLanguage('ta', 'Tamil', 'தமிழ்'),
  AppLanguage('te', 'Telugu', 'తెలుగు'),
  AppLanguage('kn', 'Kannada', 'ಕನ್ನಡ'),
  AppLanguage('ml', 'Malayalam', 'മലയാളം'),
  AppLanguage('sa', 'Sanskrit', 'संस्कृतम्'),
];

/// Flutter's Material localizations do not ship Sanskrit; widgets such as
/// date pickers fall back to Hindi (same script) in that case.
Locale materialLocaleFor(String code) =>
    code == 'sa' ? const Locale('hi') : Locale(code);

/// Translation lookup with i18next-style nested keys (`auth.login`) and
/// `{{var}}` interpolation. Missing keys fall back to English, then to the
/// supplied fallback text.
class AppStrings {
  AppStrings(this.code, this._current, this._english);

  final String code;
  final Map<String, dynamic> _current;
  final Map<String, dynamic> _english;

  static final empty = AppStrings('en', const {}, const {});

  String tr(String key, {String? fallback, Map<String, Object?>? args}) {
    final raw = _lookup(_current, key) ?? _lookup(_english, key) ?? fallback;
    var text = raw ?? key.split('.').last;
    args?.forEach((k, v) {
      text = text.replaceAll('{{$k}}', '${v ?? ''}');
    });
    return text;
  }

  String? _lookup(Map<String, dynamic> map, String key) {
    Object? node = map;
    for (final part in key.split('.')) {
      if (node is Map && node.containsKey(part)) {
        node = node[part];
      } else {
        return null;
      }
    }
    return node is String ? node : null;
  }

  static Future<Map<String, dynamic>> loadJson(
    String code, {
    AssetBundle? bundle,
  }) async {
    final raw = await (bundle ?? rootBundle).loadString(
      'assets/i18n/$code.json',
    );
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<AppStrings> load(String code, {AssetBundle? bundle}) async {
    final en = await loadJson('en', bundle: bundle);
    if (code == 'en') return AppStrings('en', en, en);
    try {
      final cur = await loadJson(code, bundle: bundle);
      return AppStrings(code, cur, en);
    } catch (_) {
      return AppStrings('en', en, en);
    }
  }
}

/// Makes [AppStrings] available below the app root.
class AppStringsScope extends InheritedWidget {
  const AppStringsScope({
    super.key,
    required this.strings,
    required super.child,
  });

  final AppStrings strings;

  static AppStrings of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppStringsScope>()?.strings ??
      AppStrings.empty;

  @override
  bool updateShouldNotify(AppStringsScope oldWidget) =>
      oldWidget.strings != strings;
}

extension TrContext on BuildContext {
  String tr(String key, [String? fallback, Map<String, Object?>? args]) =>
      AppStringsScope.of(this).tr(key, fallback: fallback, args: args);
}

// ---------------------------------------------------------------------------
// Language selection state
// ---------------------------------------------------------------------------

/// Overridden in `main.dart` with a loaded instance.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

const _langPrefKey = 'divine_language';

class LanguageController extends Notifier<String> {
  @override
  String build() {
    final saved = ref.read(sharedPreferencesProvider)?.getString(_langPrefKey);
    if (saved != null && supportedLanguages.any((l) => l.code == saved)) {
      return saved;
    }
    return 'en';
  }

  Future<void> setLanguage(String code) async {
    state = code;
    await ref.read(sharedPreferencesProvider)?.setString(_langPrefKey, code);
  }
}

final languageProvider = NotifierProvider<LanguageController, String>(
  LanguageController.new,
);

final appStringsProvider = FutureProvider<AppStrings>((ref) {
  final code = ref.watch(languageProvider);
  return AppStrings.load(code);
});
