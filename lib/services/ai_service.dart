import 'dart:math';

import '../models/card.dart';
import '../models/enums.dart';
import '../models/game_state.dart';
import '../models/player.dart';
import 'game_service.dart';

class AiService {
  AiService({Random? random}) : _random = random ?? Random();

  final Random _random;

  int calculateBid(Player player, GameState state, {List<int>? legalBids}) {
    final hand = player.hand;
    final options =
        legalBids ?? [for (var bid = 0; bid <= hand.length; bid++) bid];
    final risk = player is BotPlayer ? player.riskFactor : 0.0;
    final outcomes = List<double>.filled(hand.length + 1, 0)..[0] = 1;
    for (var index = 0; index < hand.length; index++) {
      final probability = _winProbability(hand[index], hand, state.trumpColor);
      for (var wins = index + 1; wins >= 0; wins--) {
        final lower = wins > 0 ? outcomes[wins - 1] : 0.0;
        outcomes[wins] =
            outcomes[wins] * (1 - probability) + lower * probability;
      }
    }

    double valueOf(int bid) {
      var value = risk * 10 * bid;
      for (var won = 0; won < outcomes.length; won++) {
        value += outcomes[won] * GameService.roundScore(bid, won);
      }
      return value;
    }

    var best = options.first;
    var bestValue = valueOf(best);
    for (final option in options.skip(1)) {
      final value = valueOf(option);
      if (value > bestValue) {
        best = option;
        bestValue = value;
      }
    }
    return best;
  }

  double _winProbability(Card card, List<Card> hand, CardColor? trump) {
    if (card.type == CardType.ARCANUM) return 1;
    if (card.type == CardType.SHADOW) return 0;
    if (card.isTrump(trump)) return 0.25 + 0.7 * card.value / 13;
    final holding = hand.where((other) => other.color == card.color).length;
    final base = switch (card.value) {
      13 => 0.78,
      12 => 0.56,
      11 => 0.36,
      >= 8 => 0.15,
      _ => 0.04,
    };
    return base / (1 + 0.12 * (holding - 1));
  }

  CardColor chooseTrump(Player player) {
    final suits = CardColor.values
        .where((suit) => suit != CardColor.NONE)
        .toList();
    final totals = {
      for (final suit in suits)
        suit: player.hand.fold<int>(
          0,
          (total, card) => total + (card.color == suit ? card.value + 3 : 0),
        ),
    };
    final strongest = totals.values.reduce(max);
    final best = suits.where((suit) => totals[suit] == strongest).toList();
    return best[_random.nextInt(best.length)];
  }

  Card chooseCardToPlay(Player player, GameState state) {
    final cards = player.hand
        .where((card) => GameService.followsSuit(state, player, card))
        .toList();
    if (cards.isEmpty) {
      throw StateError('Cannot choose a card from an empty hand.');
    }
    final winner = GameService.winningCard(state)?.card;
    final need = player.predictedTricks - player.wonTricks;
    final skill = player is BotPlayer ? player.skillLevel : 2;
    final risk = player is BotPlayer ? player.riskFactor : 0.0;

    cards.sort(
      (left, right) => _strength(
        left,
        player,
        state,
        skill,
      ).compareTo(_strength(right, player, state, skill)),
    );
    if (winner == null) {
      if (need <= 0) return cards.first;
      if (need >= player.hand.length || risk >= 0.3) return cards.last;
      return cards.lastWhere(
        (card) => card.type != CardType.ARCANUM,
        orElse: () => cards.last,
      );
    }

    bool beats(Card card) =>
        card.beats(winner, state.trumpColor, state.leadColor);
    if (need <= 0) {
      return cards.lastWhere((card) => !beats(card), orElse: () => cards.last);
    }

    final winning = cards.where(beats).toList();
    if (winning.isEmpty) return cards.first;
    final lastToPlay = state.currentTrick.length + 1 == state.players.length;
    if (lastToPlay) return winning.first;
    if (need >= player.hand.length || risk >= 0.3) return winning.last;
    if (skill >= 3 &&
        winning.last.type == CardType.ARCANUM &&
        winning.first.value <= 8 &&
        need >= 2) {
      return winning.last;
    }
    return winning.first;
  }

  int _strength(Card card, Player player, GameState state, int skill) {
    if (card.type == CardType.ARCANUM) return 100;
    if (card.type == CardType.SHADOW) return -1;
    final rank = card.value;
    if (card.isTrump(state.trumpColor)) return 30 + rank;
    if (skill < 3) return rank;

    // Publicly played high cards can turn a modest rank into a safe lead.
    bool higher(PlayedCard played) =>
        played.playerId != player.id &&
        played.card.color == card.color &&
        played.card.value > rank;
    var revealedHigher = 0;
    for (final trick in state.completedTricks) {
      revealedHigher += trick.cards.where(higher).length;
    }
    final knownHigher = player.hand
        .where((other) => other.color == card.color && other.value > rank)
        .length;
    return rank + revealedHigher + knownHigher;
  }
}
