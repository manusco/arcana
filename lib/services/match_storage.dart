import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/card.dart';
import '../models/enums.dart';
import '../models/game_state.dart';
import '../models/player.dart';
import 'game_service.dart';

class MatchStorage {
  static const _key = 'arcana_match_v1';
  static Future<void>? _pending;

  Future<MatchSnapshot?> read() async {
    await _pending;
    try {
      final preferences = await SharedPreferences.getInstance();
      final value = preferences.getString(_key);
      return value == null
          ? null
          : MatchSnapshot.fromJson(jsonDecode(value) as Map<String, dynamic>);
    } catch (error) {
      debugPrint('Could not restore Arcana match: $error');
      return null;
    }
  }

  void save(MatchSnapshot snapshot) {
    final value = jsonEncode(snapshot.toJson());
    _write((preferences) => preferences.setString(_key, value));
  }

  void clear() => _write((preferences) => preferences.remove(_key));

  void _write(Future<bool> Function(SharedPreferences) operation) {
    final update = (_pending ?? Future<void>.value()).then((_) async {
      try {
        final preferences = await SharedPreferences.getInstance();
        if (!await operation(preferences)) {
          debugPrint('Could not update Arcana save.');
        }
      } catch (error) {
        debugPrint('Could not update Arcana save: $error');
      }
    });
    _pending = update;
    unawaited(
      update.whenComplete(() {
        if (identical(_pending, update)) _pending = null;
      }),
    );
  }
}

class MatchSnapshot {
  const MatchSnapshot({
    required this.gameState,
    required this.phase,
    required this.length,
    required this.username,
    required this.fastPace,
  });

  final GameState gameState;
  final GamePhase phase;
  final MatchLength length;
  final String? username;
  final bool fastPace;

  static List<List<String>> _playedCards(List<PlayedCard> cards) => [
    for (final played in cards) [played.card.id, played.playerId],
  ];

  Map<String, Object?> toJson() => {
    'phase': phase.name,
    'length': length.name,
    'username': username,
    'fastPace': fastPace,
    'round': gameState.round,
    'dealer': gameState.dealerIndex,
    'actor': gameState.currentPlayerIndex,
    'trump': gameState.trumpColor?.name,
    'reveal': gameState.trumpCard?.id,
    'deck': [for (final card in gameState.deck) card.id],
    'trick': _playedCards(gameState.currentTrick),
    'tricks': [
      for (final trick in gameState.completedTricks) _playedCards(trick.cards),
    ],
    'players': [
      for (final player in gameState.players)
        {
          'id': player.id,
          'name': player.name,
          'hand': [for (final card in player.hand) card.id],
          'bid': player.hasBid ? player.predictedTricks : null,
          if (player is BotPlayer) 'risk': player.riskFactor,
          if (player is BotPlayer) 'skill': player.skillLevel,
        },
    ],
    'rounds': [
      for (final round in gameState.matchResults)
        [
          for (final score in round.scores) [score.predicted, score.won],
        ],
    ],
  };

  factory MatchSnapshot.fromJson(Map<String, dynamic> data) {
    final phase = GamePhase.values.byName(data['phase'] as String);
    if (phase == GamePhase.GAME_OVER) {
      throw const FormatException('Completed match.');
    }
    final length = MatchLength.values.byName(data['length'] as String);
    final canonicalCards = {
      for (final card in GameService.createDeck()) card.id: card,
    };
    final unused = {...canonicalCards};
    Card takeCard(Object? id) {
      final card = unused.remove(id);
      if (card == null) {
        throw const FormatException('Invalid or duplicate card.');
      }
      return card;
    }

    final seats = data['players'] as List;
    if (seats.length < 2 || seats.length > 6) {
      throw const FormatException('Invalid seat count.');
    }
    final round = data['round'] as int;
    final roundLimit = GameService.roundsFor(seats.length, length);
    if (round < 1 || round > roundLimit) {
      throw const FormatException('Invalid round.');
    }
    final players = <Player>[];
    for (final (index, row) in seats.indexed) {
      final seat = row as Map<String, dynamic>;
      final id = seat['id'] as String;
      final name = seat['name'] as String;
      final player = index == 0
          ? HumanPlayer(id: id, name: name)
          : BotPlayer(
              id: id,
              name: name,
              riskFactor: (seat['risk'] as num).toDouble(),
              skillLevel: seat['skill'] as int,
            );
      final bid = seat['bid'] as int?;
      if (bid != null && (bid < 0 || bid > round)) {
        throw const FormatException('Invalid bid.');
      }
      player
        ..hasBid = bid != null
        ..predictedTricks = bid ?? 0
        ..hand = (seat['hand'] as List).map(takeCard).toList();
      players.add(player);
    }
    final playerIds = players.map((player) => player.id).toSet();
    if (playerIds.length != players.length) {
      throw const FormatException('Duplicate seat.');
    }

    List<PlayedCard> readTrick(List rows) {
      final actors = <String>{};
      return [
        for (final row in rows)
          () {
            final item = row as List;
            final actor = item[1] as String;
            if (!playerIds.contains(actor) || !actors.add(actor)) {
              throw const FormatException('Invalid trick participants.');
            }
            return PlayedCard(card: takeCard(item[0]), playerId: actor);
          }(),
      ];
    }

    final trump = data['trump'] as String?;
    final state = GameState()
      ..round = round
      ..players = players
      ..dealerIndex = data['dealer'] as int
      ..currentPlayerIndex = data['actor'] as int
      ..trumpCard = data['reveal'] == null ? null : takeCard(data['reveal'])
      ..trumpColor = trump == null ? null : CardColor.values.byName(trump)
      ..deck = (data['deck'] as List).map(takeCard).toList()
      ..currentTrick = readTrick(data['trick'] as List);
    final validTrump = switch (state.trumpCard?.type) {
      CardType.ARCANUM => state.trumpColor != CardColor.NONE,
      CardType.NUMBER => state.trumpColor == state.trumpCard!.color,
      _ => state.trumpColor == CardColor.NONE,
    };
    if (state.dealerIndex < 0 ||
        state.dealerIndex >= players.length ||
        state.currentPlayerIndex < 0 ||
        state.currentPlayerIndex >= players.length ||
        !validTrump ||
        (state.trumpColor == null) != (phase == GamePhase.SETUP) ||
        (state.currentTrick.length == players.length) !=
            (phase == GamePhase.TRICK_RESOLVING)) {
      throw const FormatException('Invalid match phase.');
    }
    final resolvingState = GameState()..trumpColor = state.trumpColor;
    final starter = (state.dealerIndex + 1) % players.length;
    var leader = starter;
    void verifyPlayOrder(List<PlayedCard> trick) {
      for (final (position, played) in trick.indexed) {
        if (players[(leader + position) % players.length].id !=
            played.playerId) {
          throw const FormatException('Invalid play order.');
        }
      }
    }

    for (final cards in data['tricks'] as List) {
      resolvingState.currentTrick = readTrick(cards as List);
      if (resolvingState.currentTrick.length != players.length) {
        throw const FormatException('Incomplete saved trick.');
      }
      verifyPlayOrder(resolvingState.currentTrick);
      final completed = GameService.describeTrick(resolvingState);
      state.completedTricks.add(completed);
      leader = players.indexWhere((player) => player.id == completed.winnerId);
      players[leader].wonTricks++;
    }
    verifyPlayOrder(state.currentTrick);
    if (unused.isNotEmpty ||
        state.completedTricks.length > round ||
        (state.completedTricks.length == round) !=
            (phase == GamePhase.ROUND_OVER)) {
      throw const FormatException('Invalid saved cards.');
    }
    final played = state.currentTrick.map((card) => card.playerId).toSet();
    if (players.any(
      (player) =>
          player.hand.length !=
          round -
              state.completedTricks.length -
              (played.contains(player.id) ? 1 : 0),
    )) {
      throw const FormatException('Invalid hand size.');
    }
    if (phase == GamePhase.SETUP || phase == GamePhase.BIDDING) {
      final bidCount = players.where((player) => player.hasBid).length;
      if (state.completedTricks.isNotEmpty ||
          state.currentTrick.isNotEmpty ||
          bidCount >= players.length ||
          (phase == GamePhase.SETUP &&
              (bidCount != 0 || state.dealerIndex != 0)) ||
          state.currentPlayerIndex != (starter + bidCount) % players.length) {
        throw const FormatException('Invalid bidding state.');
      }
      for (var position = 0; position < players.length; position++) {
        if (players[(starter + position) % players.length].hasBid !=
            (position < bidCount)) {
          throw const FormatException('Invalid bidding order.');
        }
      }
    } else {
      final nextPosition =
          state.currentTrick.length -
          (phase == GamePhase.TRICK_RESOLVING ? 1 : 0);
      if (players.any((player) => !player.hasBid) ||
          state.currentPlayerIndex !=
              (leader + nextPosition) % players.length) {
        throw const FormatException('Invalid playing state.');
      }
    }

    final history = data['rounds'] as List;
    if (history.length != (phase == GamePhase.ROUND_OVER ? round : round - 1)) {
      throw const FormatException('Invalid score history.');
    }
    for (final (index, scores) in history.indexed) {
      final rows = scores as List;
      if (rows.length != players.length) {
        throw const FormatException('Invalid round scores.');
      }
      final roundNumber = index + 1;
      final results = <RoundPlayerResult>[];
      for (final (seat, player) in players.indexed) {
        final row = rows[seat] as List;
        final predicted = row[0] as int;
        final won = row[1] as int;
        if (min(predicted, won) < 0 || max(predicted, won) > roundNumber) {
          throw const FormatException('Invalid saved score.');
        }
        if (phase == GamePhase.ROUND_OVER &&
            roundNumber == round &&
            (predicted != player.predictedTricks || won != player.wonTricks)) {
          throw const FormatException('Saved score does not match the round.');
        }
        final delta = GameService.roundScore(predicted, won);
        player.score += delta;
        player.scoreHistory.add(player.score);
        results.add(
          RoundPlayerResult(
            playerId: player.id,
            playerName: player.name,
            predicted: predicted,
            won: won,
            delta: delta,
            total: player.score,
          ),
        );
      }
      if (results.fold<int>(0, (total, result) => total + result.won) !=
          roundNumber) {
        throw const FormatException('Invalid total tricks.');
      }
      state.matchResults.add(RoundResult(round: roundNumber, scores: results));
    }
    return MatchSnapshot(
      gameState: state,
      phase: phase,
      length: length,
      username: data['username'] as String?,
      fastPace: data['fastPace'] as bool,
    );
  }
}
