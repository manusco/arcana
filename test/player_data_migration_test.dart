import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:arcana/services/player_data_migration.dart';

Map<String, dynamic> payload() => {
  'format': 'arcana-player-data',
  'version': 1,
  'match': null,
  'language': null,
  'scores': [],
};

void main() {
  test(
    'malformed, unsupported and oversized payloads fail before storage access',
    () async {
      for (final data in [
        '{}',
        '{',
        jsonEncode(payload()..['version'] = 2),
        jsonEncode(payload()..['extra'] = true),
        jsonEncode(payload()..['language'] = 'fr'),
        jsonEncode(payload()..['match'] = 'not a saved match'),
        jsonEncode(payload()..['scores'] = List.filled(101, {})),
        jsonEncode(
          payload()
            ..['scores'] = [
              {'username': '', 'score': 5, 'date': '2026-01-01'},
            ],
        ),
        jsonEncode(
          payload()
            ..['scores'] = [
              {'username': 'Ada', 'score': '5', 'date': '2026-01-01'},
            ],
        ),
        jsonEncode(
          payload()
            ..['scores'] = [
              {'username': 'Ada', 'score': 5, 'date': 'invalid'},
            ],
        ),
        'a' * (maxPlayerDataBytes + 1),
      ]) {
        await expectLater(importPlayerData(data), throwsFormatException);
      }
    },
  );
}
