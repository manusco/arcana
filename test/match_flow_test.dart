import 'dart:convert';
import 'dart:math';

import 'package:arcana/models/enums.dart';
import 'package:arcana/models/player.dart';
import 'package:arcana/services/ai_service.dart';
import 'package:arcana/services/game_service.dart';
import 'package:arcana/services/match_storage.dart';
import 'package:arcana/viewmodels/game_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameViewModel seededMatch(int seed) => GameViewModel(
  gameService: GameService(random: Random(seed)),
  aiService: AiService(random: Random(seed)),
);

Future<void> playStep(WidgetTester tester, GameViewModel vm) async {
  final state = vm.gameState;
  if (vm.phase == GamePhase.SETUP) {
    vm.setTrumpColor(CardColor.SPIRIT);
  } else if (vm.phase == GamePhase.BIDDING &&
      state.currentPlayer is HumanPlayer) {
    expect(vm.bidOptions, isNotEmpty);
    vm.submitBid(vm.bidOptions.first);
  } else if (vm.phase == GamePhase.PLAYING &&
      state.currentPlayer is HumanPlayer) {
    vm.playCard(state.currentPlayer.hand.firstWhere(vm.canHumanPlay));
  }
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final mode in MatchLength.values) {
    for (var seats = 2; seats <= 6; seats++) {
      testWidgets('$mode reaches final standings with $seats seats', (
        tester,
      ) async {
        final vm = seededMatch(seats)..setFastPace(true);
        addTearDown(vm.dispose);
        vm.startGame(seats, null, mode);
        final rounds = mode == MatchLength.quick ? 5 : 60 ~/ seats;
        expect(vm.totalRounds, rounds);
        final points = List.filled(seats, 0);
        var expectedRound = 1;
        var remainingSteps = 3500;
        while (vm.phase != GamePhase.GAME_OVER && remainingSteps-- > 0) {
          if (vm.phase == GamePhase.ROUND_OVER) {
            expect(vm.gameState.round, expectedRound);
            expect(vm.gameState.completedTricks, hasLength(expectedRound));
            expect(vm.roundResults, hasLength(seats));
            expect(
              vm.roundResults.fold<int>(
                0,
                (total, player) => total + player.won,
              ),
              expectedRound,
            );
            expect(
              vm.roundResults.fold<int>(
                0,
                (total, player) => total + player.predicted,
              ),
              isNot(expectedRound),
              reason: 'Dealer bid restriction',
            );
            for (final (seat, result) in vm.roundResults.indexed) {
              final miss = (result.predicted - result.won).abs();
              final delta = miss == 0 ? 20 + 10 * result.won : -10 * miss;
              expect(result.delta, delta);
              points[seat] += delta;
              expect(result.total, points[seat]);
            }
            expectedRound++;
            vm.continueRound();
          } else {
            await playStep(tester, vm);
          }
        }
        expect(vm.phase, GamePhase.GAME_OVER);
        expect(
          vm.matchResults.map((result) => result.round),
          orderedEquals(List.generate(rounds, (index) => index + 1)),
        );
        expect(await vm.hasSavedMatch(), false);
      });
    }
  }

  testWidgets('restart cancels the previous delayed bid', (tester) async {
    final vm = seededMatch(44);
    addTearDown(vm.dispose);
    vm.startGame(4, 'Old match');
    vm.setTrumpColor(CardColor.BLOOD);
    await tester.pump(const Duration(milliseconds: 150));
    final discardedBot = vm.gameState.currentPlayer;
    vm.startGame(2, 'New match');
    vm.setTrumpColor(CardColor.NATURE);
    await tester.pump(const Duration(milliseconds: 125));

    expect(discardedBot.hasBid, false);
    expect(vm.gameState.players.where((player) => player.hasBid), isEmpty);
    await tester.pump(const Duration(milliseconds: 150));
    expect(vm.gameState.players.where((player) => player.hasBid), hasLength(1));
    expect(vm.gameState.players.first.name, 'New match');
  });

  testWidgets(
    'leaving the table pauses the pending turn and fast pace shortens it',
    (tester) async {
      final vm = seededMatch(44);
      addTearDown(vm.dispose);
      vm.startGame(2);
      vm.setTrumpColor(CardColor.NATURE);
      await tester.pump(const Duration(milliseconds: 150));
      final bidder = vm.gameState.currentPlayer;
      vm.setTableActive(false);
      await tester.pump(const Duration(seconds: 2));
      expect(bidder.hasBid, false);

      expect(await vm.resumeMatch(), true);
      vm.setFastPace(true);
      await tester.pump(const Duration(milliseconds: 89));
      expect(bidder.hasBid, false);
      await tester.pump(const Duration(milliseconds: 1));
      expect(bidder.hasBid, true);
      expect(vm.gameState.currentPlayer, isA<HumanPlayer>());
    },
  );

  testWidgets(
    'checkpoint restores a trick that is waiting to resolve exactly once',
    (tester) async {
      final original = seededMatch(3)..setFastPace(true);
      original.startGame(2, 'Prophet', MatchLength.quick);
      var steps = 30;
      while (original.phase != GamePhase.TRICK_RESOLVING && steps-- > 0) {
        if (original.phase == GamePhase.SETUP) {
          original.setTrumpColor(CardColor.BLOOD);
        }
        if (original.phase == GamePhase.BIDDING &&
            original.gameState.currentPlayer is HumanPlayer) {
          original.submitBid(-1);
          expect(original.gameState.currentPlayer.hasBid, false);
          original.submitBid(original.bidOptions.first);
        }
        if (original.phase == GamePhase.PLAYING &&
            original.gameState.currentPlayer is HumanPlayer) {
          final card = original.gameState.currentPlayer.hand.firstWhere(
            original.canHumanPlay,
          );
          original.playCard(card);
          original.playCard(card);
        }
        await tester.pump(const Duration(milliseconds: 110));
      }
      expect(original.phase, GamePhase.TRICK_RESOLVING);
      final winner = original.trickResolution!.winnerId;
      final cards = original.gameState.currentTrick
          .map((item) => item.card.id)
          .toList();
      original.dispose();

      final resumed = seededMatch(41);
      addTearDown(resumed.dispose);
      expect(await resumed.hasSavedMatch(), true);
      expect(await resumed.resumeMatch(), true);
      expect(resumed.username, 'Prophet');
      expect(resumed.matchLength, MatchLength.quick);
      expect(resumed.phase, GamePhase.TRICK_RESOLVING);
      expect(resumed.gameState.currentTrick.map((item) => item.card.id), cards);
      expect(resumed.trickResolution!.winnerId, winner);
      await tester.pump(const Duration(milliseconds: 350));
      expect(resumed.phase, GamePhase.ROUND_OVER);
      expect(
        resumed.roundResults
            .firstWhere((result) => result.playerId == winner)
            .won,
        1,
      );
      expect(resumed.matchResults, hasLength(1));
      expect(resumed.gameState.completedTricks, hasLength(1));
    },
  );

  test('duplicate cards in local saves are rejected', () {
    final service = GameService(random: Random(21));
    final human = HumanPlayer(id: '1', name: 'Human');
    final bot = BotPlayer(id: '2', name: 'Bot');
    service.initGame([human, bot]);
    service.startRound();
    final state = service.gameState;
    state.trumpColor ??= CardColor.BLOOD;
    final snapshot = MatchSnapshot(
      gameState: state,
      phase: GamePhase.BIDDING,
      length: MatchLength.classic,
      username: null,
      fastPace: false,
    );
    final exported =
        jsonDecode(jsonEncode(snapshot.toJson())) as Map<String, dynamic>;
    expect(
      MatchSnapshot.fromJson(exported).gameState.deck.map((card) => card.id),
      orderedEquals(state.deck.map((card) => card.id)),
    );
    final players = exported['players'] as List;
    exported['actor'] = 0;
    expect(() => MatchSnapshot.fromJson(exported), throwsFormatException);
    exported['actor'] = 1;
    players.last['hand'][0] = players.first['hand'][0];
    expect(() => MatchSnapshot.fromJson(exported), throwsFormatException);
  });
}
