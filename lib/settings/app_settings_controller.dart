import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppLanguage {
  english('en'),
  malay('ms'),
  chinese('zh');

  const AppLanguage(this.code);

  final String code;

  Locale get locale => Locale(code);

  static AppLanguage fromCode(String? code) {
    return AppLanguage.values.firstWhere(
      (language) => language.code == code,
      orElse: () => AppLanguage.english,
    );
  }
}

class AppSettingsController extends ChangeNotifier {
  AppSettingsController({SharedPreferences? preferences}) {
    _preferences = preferences;
  }

  static const _languageKey = 'app_language';
  static const _darkModeKey = 'dark_mode';

  SharedPreferences? _preferences;
  AppLanguage _language = AppLanguage.english;
  ThemeMode _themeMode = ThemeMode.light;

  AppLanguage get language => _language;
  Locale get locale => _language.locale;
  ThemeMode get themeMode => _themeMode;

  Future<void> load() async {
    _preferences ??= await SharedPreferences.getInstance();
    _language = AppLanguage.fromCode(_preferences?.getString(_languageKey));
    _themeMode = (_preferences?.getBool(_darkModeKey) ?? false)
        ? ThemeMode.dark
        : ThemeMode.light;
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage language) async {
    if (_language == language) return;
    _language = language;
    notifyListeners();
    await _preferences?.setString(_languageKey, language.code);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await _preferences?.setBool(_darkModeKey, mode == ThemeMode.dark);
  }
}
