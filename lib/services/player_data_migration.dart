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
  return _encodeArchive(match, language, scores);
}

String _encodeArchive(
  String? match,
  String? language,
  List<HighScoreEntry> scores,
) {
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

  late String? latestLanguage;
  late List<HighScoreEntry> top;
  String? destinationMatch;
  void prepare(String? existing) {
    _validateMatch(existing);
    destinationMatch = existing ?? match;
    latestLanguage = _validateLanguage(readMigrationPreference('language'));
    top = prepareMergedScores(
      match: destinationMatch,
      language: latestLanguage ?? language,
      existing: _decodeScores(readMigrationPreference('scores')),
      incoming: scores,
    );
  }

  var matchStatus = 'absent';
  try {
    if (match == null) {
      prepare(await readMigrationCheckpoint());
    } else {
      // Check the final archive inside the transaction, before adding a save.
      final inserted = await insertMigrationCheckpoint(match, prepare);
      matchStatus = inserted
          ? (match.isEmpty ? 'cleared' : 'imported')
          : 'kept';
      // Another tab may have changed preferences while the write committed.
      prepare(destinationMatch);
    }
  } on FormatException {
    throw StateError('Existing Arcana data is invalid.');
  }

  final languageStatus = language == null
      ? 'absent'
      : latestLanguage != null
      ? 'kept'
      : 'imported';
  if (languageStatus == 'imported') {
    writeMigrationPreference('language', language!);
  }
  if (scores.isNotEmpty) {
    writeMigrationPreference(
      'scores',
      jsonEncode(top.map((entry) => entry.toJson()).toList()),
    );
  }
  return PlayerDataImportResult(matchStatus, languageStatus, top.length);
}

class PlayerDataMergeTooLarge implements Exception {
  const PlayerDataMergeTooLarge();
}

List<HighScoreEntry> prepareMergedScores({
  required String? match,
  required String? language,
  required List<HighScoreEntry> existing,
  required List<HighScoreEntry> incoming,
}) {
  final top = incoming.isEmpty ? existing : _mergeScores(existing, incoming);
  try {
    _encodeArchive(match, language, top);
  } on FormatException {
    throw const PlayerDataMergeTooLarge();
  }
  return top;
}

List<HighScoreEntry> _mergeScores(
  List<HighScoreEntry> existing,
  List<HighScoreEntry> incoming,
) {
  final merged = <String, HighScoreEntry>{};
  for (final entry in [...existing, ...incoming]) {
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
  return ranked.take(100).toList();
}
