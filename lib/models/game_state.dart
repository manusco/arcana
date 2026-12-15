import 'card.dart';
import 'player.dart';
import 'enums.dart';

class PlayedCard {
  final Card card;
  final String playerId;

  const PlayedCard({required this.card, required this.playerId});
}

class TrickResolution {
  TrickResolution({
    required this.winner,
    required this.reason,
    required List<PlayedCard> cards,
  }) : cards = List.unmodifiable(cards);

  final PlayedCard winner;
  final TrickWinReason reason;
  final List<PlayedCard> cards;

  String get winnerId => winner.playerId;
  Card get winningCard => winner.card;
}

class RoundPlayerResult {
  const RoundPlayerResult({
    required this.playerId,
    required this.playerName,
    required this.predicted,
    required this.won,
    required this.delta,
    required this.total,
  });

  final String playerId;
  final String playerName;
  final int predicted;
  final int won;
  final int delta;
  final int total;
}

class RoundResult {
  RoundResult({required this.round, required List<RoundPlayerResult> scores})
    : scores = List.unmodifiable(scores);

  final int round;
  final List<RoundPlayerResult> scores;
}

class GameState {
  int round = 1;
  List<Player> players = [];
  List<Card> deck = [];
  Card? trumpCard;
  CardColor? trumpColor;
  List<PlayedCard> currentTrick = [];
  final List<TrickResolution> completedTricks = [];
  final List<RoundResult> matchResults = [];
  int currentPlayerIndex = 0;
  int dealerIndex = 0;

  // Helper to get current player
  Player get currentPlayer => players[currentPlayerIndex];

  // Helper to get lead color of the current trick
  CardColor? get leadColor {
    if (currentTrick.isEmpty) return null;
    // Shadows defer the lead. An opening Arcanum leaves the suit unrestricted.
    for (var played in currentTrick) {
      if (played.card.type != CardType.SHADOW) {
        return played.card.color;
      }
    }
    return null;
  }
}
