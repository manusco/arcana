import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/translations.dart';
import 'player_data_preferences.dart';
import 'player_data_lock.dart';

class LocalizationService extends ChangeNotifier {
  Locale _currentLocale = const Locale('en');

  Locale get currentLocale => _currentLocale;

  LocalizationService() {
    _loadLocale();
  }

  Future<void> _loadLocale() async {
    final prefs = await SharedPreferences.getInstance();
    final String? languageCode = prefs.getString(languagePreferenceKey);
    if (languageCode != null) {
      _currentLocale = Locale(languageCode);
      notifyListeners();
    }
  }

  Future<void> changeLocale(String languageCode) async {
    _currentLocale = Locale(languageCode);
    notifyListeners();
    await withPlayerDataLock(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(languagePreferenceKey, languageCode);
    });
  }

  String translate(String key) {
    final Map<String, String> localizedStrings =
        Translations.languages[_currentLocale.languageCode] ??
        Translations.languages['en']!;
    return localizedStrings[key] ?? key;
  }
}
