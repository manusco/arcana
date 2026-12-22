import 'dart:convert';
import 'package:web/web.dart' as web;
import 'match_storage_web.dart';
import 'player_data_preferences.dart';

const _checkpoint = 'arcana_match_v1';
Future<String?> readMigrationCheckpoint() => readMigrationMatch(_checkpoint);
Future<bool> insertMigrationCheckpoint(
  String value,
  void Function(String?) validate,
) => insertMigrationMatch(_checkpoint, value, validate);

String _key(String kind) => switch (kind) {
  'language' => 'flutter.$languagePreferenceKey',
  'scores' => 'flutter.$highScorePreferenceKey',
  _ => throw ArgumentError.value(kind),
};

String? readMigrationPreference(String kind) {
  final stored = web.window.localStorage.getItem(_key(kind));
  return stored == null ? null : jsonDecode(stored) as String;
}

void writeMigrationPreference(String kind, String value) {
  web.window.localStorage.setItem(_key(kind), jsonEncode(value));
  if (readMigrationPreference(kind) != value) {
    throw StateError('Preference could not be verified.');
  }
}
