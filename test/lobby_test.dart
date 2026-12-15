import 'package:arcana/models/enums.dart';
import 'package:arcana/models/game_state.dart';
import 'package:arcana/models/player.dart';
import 'package:arcana/screens/arcana_dialogs.dart';
import 'package:arcana/screens/arcana_lobby.dart';
import 'package:arcana/screens/arcana_results.dart';
import 'package:arcana/services/localization_service.dart';
import 'package:arcana/theme/arcana_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'German lobby makes resume and reference actions reachable at 320 px',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final loc = LocalizationService();
      await loc.changeLocale('de');
      addTearDown(loc.dispose);
      var resumed = false;
      var openedRules = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: ArcanaTheme.dark,
          home: Scaffold(
            body: ArcanaLobby(
              loc: loc,
              canResume: true,
              resuming: false,
              onResume: () => resumed = true,
              onNewMatch: () {},
              onRules: () => openedRules = true,
              onRecords: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final resume = find.text('Spiel fortsetzen');
      await tester.ensureVisible(resume);
      await tester.tap(resume);
      expect(resumed, isTrue);
      final rules = find.text('Spielanleitung');
      await tester.ensureVisible(rules);
      await tester.tap(rules);
      expect(openedRules, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('canceling match replacement keeps the chosen setup', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final loc = LocalizationService();
    addTearDown(loc.dispose);
    MatchSetup? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: ArcanaTheme.dark,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showArcanaDialog<MatchSetup>(
                  context,
                  loc,
                  'New match',
                  (_) => MatchSetupForm(
                    loc: loc,
                    initial: (
                      players: 4,
                      name: null,
                      length: MatchLength.classic,
                      fast: false,
                    ),
                    replacing: true,
                  ),
                );
              },
              child: const Text('Open setup'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open setup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quick'));
    await tester.pumpAndSettle();
    expect(find.text('5 rounds'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Quick')).style?.color,
      ArcanaTheme.gold,
    );

    final play = find.text('Play');
    await tester.ensureVisible(play);
    await tester.tap(play);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('5 rounds'), findsOneWidget);
    expect(result, isNull);

    await tester.ensureVisible(play);
    await tester.tap(play);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'New match'));
    await tester.pumpAndSettle();
    expect(result?.length, MatchLength.quick);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a tied finish shares first place and exposes the round breakdown',
    (tester) async {
      final loc = LocalizationService();
      addTearDown(loc.dispose);
      final players = [
        HumanPlayer(id: 'p1', name: 'You')..score = 10,
        BotPlayer(id: 'b1', name: 'Mio')..score = 10,
      ];
      final rounds = [
        RoundResult(
          round: 1,
          scores: const [
            RoundPlayerResult(
              playerId: 'p1',
              playerName: 'You',
              predicted: 0,
              won: 0,
              delta: 20,
              total: 20,
            ),
            RoundPlayerResult(
              playerId: 'b1',
              playerName: 'Mio',
              predicted: 0,
              won: 1,
              delta: -10,
              total: -10,
            ),
          ],
        ),
        RoundResult(
          round: 2,
          scores: const [
            RoundPlayerResult(
              playerId: 'p1',
              playerName: 'You',
              predicted: 1,
              won: 2,
              delta: -10,
              total: 10,
            ),
            RoundPlayerResult(
              playerId: 'b1',
              playerName: 'Mio',
              predicted: 0,
              won: 0,
              delta: 20,
              total: 10,
            ),
          ],
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: ArcanaTheme.dark,
          home: Scaffold(
            body: Builder(
              builder: (context) => ArcanaResults(
                loc: loc,
                players: players,
                rounds: rounds,
                onPlayAgain: () {},
                onLobby: () {},
                onHistory: () => showArcanaDialog<void>(
                  context,
                  loc,
                  'Round history',
                  (_) => RoundHistory(loc: loc, rounds: rounds),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('You and Mio tie for first'), findsOneWidget);
      expect(find.text('You placed #1 of 2'), findsOneWidget);
      expect(find.text('1 of 2 prophecies exact'), findsOneWidget);
      final rows = tester.widgetList<StandingRow>(find.byType(StandingRow));
      expect(rows.map((row) => row.rank), [1, 1]);
      await tester.tap(find.text('Round history'));
      await tester.pumpAndSettle();
      expect(find.text('Round 1'), findsOneWidget);
      expect(find.text('Round 2'), findsOneWidget);
      expect(find.text('Predicted 1, won 2: -10'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
