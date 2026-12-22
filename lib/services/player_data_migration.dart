import 'dart:convert';

import 'high_score_service.dart';
import 'match_storage.dart';
import 'player_data_lock.dart';
import 'player_data_storage_native.dart'
    if (dart.library.js_interop) 'player_data_storage_web.dart';

const maxPlayerDataBytes = 1024 * 1024;

class PlayerDataImportResult {
  const PlayerDataImportResult(this.match, this.language, this.scores);
  final String match;
  final String language;
  final int scores;
}

void _validateMatch(String? value) {
  if (value != null && value.isNotEmpty) {
    try {
      MatchSnapshot.fromJson(jsonDecode(value) as Map<String, dynamic>);
    } catch (_) {
      throw const FormatException('Invalid saved match.');
    }
  }
}

String? _validateLanguage(Object? value) {
  if (value == null || value == 'en' || value == 'de') return value as String?;
  throw const FormatException('Invalid language.');
}

List<HighScoreEntry> _validateScores(Object? values) {
  if (values is! List || values.length > 100) {
    throw const FormatException('Invalid score list.');
  }
  return values.map((value) {
    if (value is! Map<String, dynamic> ||
        value.length != 3 ||
        value['username'] is! String ||
        (value['username'] as String).isEmpty ||
        value['score'] is! int ||
        value['date'] is! String) {
      throw const FormatException('Invalid score.');
    }
    return HighScoreEntry.fromJson(value);
  }).toList();
}

List<HighScoreEntry> _decodeScores(String? value) =>
    value == null ? [] : _validateScores(jsonDecode(value));

Future<String> exportPlayerData() => withPlayerDataLock(_exportPlayerData);

Future<String> _exportPlayerData() async {
  final match = await readMigrationCheckpoint();
  _validateMatch(match);
  final language = _validateLanguage(readMigrationPreference('language'));
  final scores = _decodeScores(readMigrationPreference('scores'));
  final encoded = jsonEncode({
    'format': 'arcana-player-data',
    'version': 1,
    'match': match,
    'language': language,
    'scores': scores.map((entry) => entry.toJson()).toList(),
  });
  if (utf8.encode(encoded).length > maxPlayerDataBytes) {
    throw const FormatException('Player data is too large.');
  }
  return encoded;
}

Future<PlayerDataImportResult> importPlayerData(String json) =>
    withPlayerDataLock(() => _importPlayerData(json));

Future<PlayerDataImportResult> _importPlayerData(String json) async {
  if (json.length > maxPlayerDataBytes ||
      utf8.encode(json).length > maxPlayerDataBytes) {
    throw const FormatException('Player data is too large.');
  }
  final data = jsonDecode(json);
  if (data is! Map<String, dynamic> ||
      data.length != 5 ||
      data['format'] != 'arcana-player-data' ||
      data['version'] is! int ||
      data['version'] != 1 ||
      !data.containsKey('match') ||
      !data.containsKey('language') ||
      !data.containsKey('scores')) {
    throw const FormatException('Invalid player data format.');
  }
  if (data['match'] != null && data['match'] is! String) {
    throw const FormatException('Invalid match.');
  }
  final match = data['match'] as String?;
  _validateMatch(match);
  final language = _validateLanguage(data['language']);
  final scores = _validateScores(data['scores']);

  try {
    _validateMatch(await readMigrationCheckpoint());
    _validateLanguage(readMigrationPreference('language'));
    _decodeScores(readMigrationPreference('scores'));
  } on FormatException {
    throw StateError('Existing Arcana data is invalid.');
  }
  final matchStatus = match == null
      ? 'absent'
      : await insertMigrationCheckpoint(match, _validateMatch)
      ? (match.isEmpty ? 'cleared' : 'imported')
      : 'kept';

  // Re-read synchronously after the checkpoint transaction in case another
  // tab wrote preferences while it was awaiting commit.
  final latestLanguage = _validateLanguage(readMigrationPreference('language'));
  final latestScores = _decodeScores(readMigrationPreference('scores'));
  final languageStatus = language == null
      ? 'absent'
      : latestLanguage != null
      ? 'kept'
      : 'imported';
  if (languageStatus == 'imported') {
    writeMigrationPreference('language', language!);
  }
  final merged = <String, HighScoreEntry>{};
  for (final entry in [...latestScores, ...scores]) {
    final prior = merged[entry.username];
    if (prior == null || entry.score > prior.score) {
      merged[entry.username] = entry;
    }
  }
  final ranked = merged.values.toList();
  final order = {
    for (final (index, entry) in ranked.indexed) entry.username: index,
  };
  ranked.sort((a, b) {
    final score = b.score.compareTo(a.score);
    return score != 0
        ? score
        : order[a.username]!.compareTo(order[b.username]!);
  });
  final top = ranked.take(100).toList();
  if (scores.isNotEmpty) {
    writeMigrationPreference(
      'scores',
      jsonEncode(top.map((entry) => entry.toJson()).toList()),
    );
  }
  return PlayerDataImportResult(
    matchStatus,
    languageStatus,
    scores.isEmpty ? latestScores.length : top.length,
  );
}
