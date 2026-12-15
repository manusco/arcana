import 'dart:math';

import '../models/card.dart';
import '../models/enums.dart';
import '../models/game_state.dart';
import '../models/player.dart';

class GameService {
  GameService({Random? random, GameState? restoredState})
    : _random = random ?? Random(),
      gameState = restoredState ?? GameState();

  final GameState gameState;
  final Random _random;

  static int roundsFor(int playerCount, MatchLength length) =>
      length == MatchLength.quick ? 5 : 60 ~/ playerCount;

  void initGame(List<Player> players) {
    gameState
      ..players = players
      ..round = 1
      ..dealerIndex = 0
      ..currentPlayerIndex = 1 % players.length;
    gameState.matchResults.clear();
  }

  static List<Card> createDeck() => [
    for (final suit in CardColor.values.where((suit) => suit != CardColor.NONE))
      for (var rank = 1; rank <= 13; rank++)
        Card(
          type: CardType.NUMBER,
          color: suit,
          value: rank,
          id: '${suit.name}_$rank',
          imageAssetPath: 'assets/cards/${suit.name.toLowerCase()}_$rank.png',
        ),
    for (var copy = 0; copy < 4; copy++)
      Card(
        type: CardType.ARCANUM,
        color: CardColor.NONE,
        value: 14,
        id: 'ARCANUM_$copy',
        imageAssetPath: 'assets/cards/arcanum.png',
      ),
    for (var copy = 0; copy < 4; copy++)
      Card(
        type: CardType.SHADOW,
        color: CardColor.NONE,
        id: 'SHADOW_$copy',
        imageAssetPath: 'assets/cards/shadow.png',
      ),
  ];

  void startRound() {
    final deck = createDeck()..shuffle(_random);
    if (gameState.round * gameState.players.length > deck.length) {
      throw StateError('Insufficient cards for round ${gameState.round}.');
    }

    gameState
      ..currentTrick.clear()
      ..completedTricks.clear()
      ..deck = deck;
    for (final player in gameState.players) {
      player.resetRound();
    }
    for (var index = 0; index < gameState.round; index++) {
      for (final player in gameState.players) {
        player.hand.add(deck.removeLast());
      }
    }
    for (final player in gameState.players) {
      player.hand.sort((left, right) {
        if (left.type != right.type) {
          return left.type.index.compareTo(right.type.index);
        }
        if (left.color != right.color) {
          return left.color.index.compareTo(right.color.index);
        }
        return left.value.compareTo(right.value);
      });
    }

    final reveal = deck.isEmpty ? null : deck.removeLast();
    gameState
      ..trumpCard = reveal
      ..trumpColor = switch (reveal?.type) {
        CardType.ARCANUM => null,
        CardType.NUMBER => reveal!.color,
        _ => CardColor.NONE,
      }
      ..currentPlayerIndex =
          (gameState.dealerIndex + 1) % gameState.players.length;
  }

  List<int> legalBids() {
    final current = gameState.currentPlayer;
    if (current.hasBid || gameState.trumpColor == null) return const [];
    int? excluded;
    if (gameState.currentPlayerIndex == gameState.dealerIndex) {
      final declared = gameState.players.fold<int>(
        0,
        (sum, player) => sum + (player.hasBid ? player.predictedTricks : 0),
      );
      excluded = gameState.round - declared;
    }
    return [
      for (var bid = 0; bid <= gameState.round; bid++)
        if (bid != excluded) bid,
    ];
  }

  bool submitBid(int bid) {
    if (!legalBids().contains(bid)) return false;
    gameState.currentPlayer
      ..predictedTricks = bid
      ..hasBid = true;
    if (gameState.currentPlayerIndex != gameState.dealerIndex) {
      gameState.currentPlayerIndex =
          (gameState.currentPlayerIndex + 1) % gameState.players.length;
    } else {
      gameState.currentPlayerIndex =
          (gameState.dealerIndex + 1) % gameState.players.length;
    }
    return true;
  }

  static CardColor? requiredFollowSuit(GameState state, Player player) {
    final lead = state.leadColor;
    if (lead == null || lead == CardColor.NONE) return null;
    return player.hand.any((card) => card.color == lead) ? lead : null;
  }

  static bool followsSuit(GameState state, Player player, Card card) {
    if (card.type != CardType.NUMBER) return true;
    final required = requiredFollowSuit(state, player);
    return required == null || card.color == required;
  }

  bool isValidMove(Player player, Card card) {
    return gameState.trumpColor != null &&
        gameState.currentTrick.length < gameState.players.length &&
        identical(gameState.currentPlayer, player) &&
        player.hasBid &&
        player.hand.contains(card) &&
        followsSuit(gameState, player, card);
  }

  void playCard(Player player, Card card) {
    if (!isValidMove(player, card)) {
      throw StateError('Invalid move: ${card.id}.');
    }
    player.hand.remove(card);
    gameState.currentTrick.add(PlayedCard(card: card, playerId: player.id));
    if (gameState.currentTrick.length < gameState.players.length) {
      gameState.currentPlayerIndex =
          (gameState.currentPlayerIndex + 1) % gameState.players.length;
    }
  }

  static PlayedCard? winningCard(GameState state) {
    if (state.currentTrick.isEmpty) return null;
    return state.currentTrick.reduce(
      (current, challenger) =>
          challenger.card.beats(current.card, state.trumpColor, state.leadColor)
          ? challenger
          : current,
    );
  }

  static TrickResolution describeTrick(GameState state) {
    final winner = winningCard(state);
    if (winner == null) throw StateError('Cannot resolve an empty trick.');
    final reason = switch (winner.card.type) {
      CardType.ARCANUM => TrickWinReason.firstArcanum,
      CardType.SHADOW => TrickWinReason.firstShadow,
      CardType.NUMBER =>
        winner.card.isTrump(state.trumpColor)
            ? TrickWinReason.highestTrump
            : TrickWinReason.highestLead,
    };
    return TrickResolution(
      winner: winner,
      reason: reason,
      cards: state.currentTrick,
    );
  }

  Player evaluateTrickWinner() {
    final winner = describeTrick(gameState);
    return gameState.players.firstWhere(
      (player) => player.id == winner.winnerId,
    );
  }

  TrickResolution finishTrick() {
    if (gameState.currentTrick.length != gameState.players.length) {
      throw StateError('Cannot finish an incomplete trick.');
    }
    final trick = describeTrick(gameState);
    final winnerIndex = gameState.players.indexWhere(
      (player) => player.id == trick.winnerId,
    );
    gameState.players[winnerIndex].wonTricks++;
    gameState
      ..completedTricks.add(trick)
      ..currentTrick.clear()
      ..currentPlayerIndex = winnerIndex;
    return trick;
  }

  static int roundScore(int predicted, int won) {
    final difference = (predicted - won).abs();
    return difference == 0 ? 20 + 10 * won : -10 * difference;
  }

  RoundResult finishRound() {
    if (gameState.completedTricks.length != gameState.round ||
        gameState.matchResults.length >= gameState.round) {
      throw StateError('Cannot score this round.');
    }
    final scores = <RoundPlayerResult>[];
    for (final player in gameState.players) {
      final delta = roundScore(player.predictedTricks, player.wonTricks);
      player.score += delta;
      player.scoreHistory.add(player.score);
      scores.add(
        RoundPlayerResult(
          playerId: player.id,
          playerName: player.name,
          predicted: player.predictedTricks,
          won: player.wonTricks,
          delta: delta,
          total: player.score,
        ),
      );
    }
    final result = RoundResult(round: gameState.round, scores: scores);
    gameState.matchResults.add(result);
    return result;
  }

  void nextRound() {
    gameState.round++;
    gameState.dealerIndex =
        (gameState.dealerIndex + 1) % gameState.players.length;
    startRound();
  }
}
