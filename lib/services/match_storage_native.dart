import 'package:shared_preferences/shared_preferences.dart';

Future<String?> readStoredMatch(String key) async =>
    (await SharedPreferences.getInstance()).getString(key);

Future<void> writeStoredMatch(String key, String? value) async {
  final preferences = await SharedPreferences.getInstance();
  final saved = value == null
      ? await preferences.remove(key)
      : await preferences.setString(key, value);
  if (!saved) throw StateError('Could not update match storage.');
}
