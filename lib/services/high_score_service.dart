import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'player_data_preferences.dart';
import 'player_data_lock.dart';

class HighScoreEntry {
  final String username;
  final int score;
  final DateTime date;

  HighScoreEntry({
    required this.username,
    required this.score,
    required this.date,
  });

  Map<String, dynamic> toJson() => {
    'username': username,
    'score': score,
    'date': date.toIso8601String(),
  };

  factory HighScoreEntry.fromJson(Map<String, dynamic> json) => HighScoreEntry(
    username: json['username'] as String,
    score: json['score'] as int,
    date: DateTime.parse(json['date'] as String),
  );
}

class HighScoreService {
  Future<List<HighScoreEntry>> getHighScores() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final String? data = prefs.getString(highScorePreferenceKey);
    if (data == null) return [];

    try {
      final List<dynamic> jsonList = jsonDecode(data);
      final scores = jsonList
          .map((json) => HighScoreEntry.fromJson(json as Map<String, dynamic>))
          .toList();
      scores.sort((a, b) => b.score.compareTo(a.score));
      return scores;
    } catch (e) {
      return [];
    }
  }

  Future<void> saveHighScore(String username, int score) async {
    if (username.isEmpty) return;
    await withPlayerDataLock(() => _saveHighScore(username, score));
  }

  Future<void> _saveHighScore(String username, int score) async {
    final scores = await getHighScores();

    // Check if user already has a score
    final existingIndex = scores.indexWhere((e) => e.username == username);
    if (existingIndex != -1) {
      // Only update if new score is higher
      if (score > scores[existingIndex].score) {
        scores[existingIndex] = HighScoreEntry(
          username: username,
          score: score,
          date: DateTime.now(),
        );
      } else {
        return; // Don't save if score isn't better
      }
    } else {
      scores.add(
        HighScoreEntry(username: username, score: score, date: DateTime.now()),
      );
    }

    // Keep top 100 scores
    scores.sort((a, b) => b.score.compareTo(a.score));
    final topScores = scores.take(100).toList();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      highScorePreferenceKey,
      jsonEncode(topScores.map((e) => e.toJson()).toList()),
    );
  }
}
