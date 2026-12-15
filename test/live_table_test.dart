import 'dart:math';

import 'package:arcana/models/enums.dart';
import 'package:arcana/services/game_service.dart';
import 'package:arcana/services/localization_service.dart';
import 'package:arcana/theme/arcana_theme.dart';
import 'package:arcana/viewmodels/game_viewmodel.dart';
import 'package:arcana/widgets/card_widget.dart';
import 'package:arcana/widgets/live_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'phone table exposes the bid, keyboard play and a persistent round result',
    (tester) async {
      final vm = GameViewModel(gameService: GameService(random: Random(5)))
        ..setFastPace(true);
      final loc = LocalizationService();
      addTearDown(loc.dispose);

      vm.startGame(6, 'A very long player name', MatchLength.quick);
      await showTable(tester, vm, loc, const Size(320, 640));
      if (vm.phase == GamePhase.SETUP) {
        final choice = find.widgetWithText(OutlinedButton, 'Blood');
        await tester.ensureVisible(choice);
        await tester.tap(choice);
        await tester.pump();
        expect(vm.gameState.trumpColor, CardColor.BLOOD);
      }
      await pumpUntil(tester, () => vm.bidOptions.isNotEmpty);
      expect(find.text('Make your prophecy'), findsOneWidget);
      expect(find.text('Varius'), findsOneWidget);
      final bid = find.byKey(ValueKey('bid-${vm.bidOptions.first}'));
      await tester.ensureVisible(bid);
      await tester.tap(bid);
      await pumpUntil(
        tester,
        () =>
            vm.phase == GamePhase.PLAYING &&
            vm.gameState.currentPlayerIndex == 0,
      );

      expect(find.text('Your turn'), findsOneWidget);
      final playable = find.byWidgetPredicate(
        (widget) => widget is CardWidget && widget.onTap != null,
      );
      expect(playable, findsOneWidget);
      for (var attempt = 0; attempt < 12; attempt++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final focused = FocusManager.instance.primaryFocus?.context;
        if (focused?.findAncestorWidgetOfExactType<CardWidget>() != null) break;
      }
      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<CardWidget>(),
        isNotNull,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await pumpUntil(tester, () => vm.phase == GamePhase.ROUND_OVER);

      final verdict = vm.roundResults.first.delta > 0
          ? 'Prophecy fulfilled'
          : 'Prophecy missed';
      expect(find.text(verdict), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(find.text(verdict), findsOneWidget);
      final lastTrick = find.text('Last trick');
      await tester.ensureVisible(lastTrick);
      await tester.tap(lastTrick);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(CardWidget), findsNWidgets(6));
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      final advance = find.byKey(const ValueKey('continue-round'));
      await tester.ensureVisible(advance);
      await tester.tap(advance);
      await tester.pump();
      expect(vm.gameState.round, 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      vm.dispose();
    },
  );

  testWidgets(
    'enter a late classic bid and inspect the hand in German on short landscape',
    (tester) async {
      final service = GameService(random: Random(9));
      final vm = GameViewModel(gameService: service);
      final loc = LocalizationService();
      addTearDown(loc.dispose);
      await loc.changeLocale('de');

      vm.startGame(2, 'Spielerin');
      // Set up the last deal through the real engine, then let its scheduled bot
      // bid produce the human bid options for the actual 30-card hand.
      service.gameState.round = 30;
      service.startRound();
      if (vm.phase == GamePhase.SETUP) {
        vm.startGame(2, 'Spielerin');
        service.gameState.round = 30;
        service.startRound();
      }
      expect(vm.phase, GamePhase.BIDDING);
      await showTable(tester, vm, loc, const Size(640, 320), textScale: 1.3);
      await pumpUntil(tester, () => vm.bidOptions.isNotEmpty);
      expect(find.text('Runde 30 von 30'), findsOneWidget);
      expect(find.text('Kein Trumpf'), findsOneWidget);
      expect(find.text('Deine Hand · 30'), findsOneWidget);
      final input = find.byType(TextField);
      await tester.ensureVisible(input);
      final bid = vm.bidOptions.last;
      await tester.enterText(input, '$bid');
      await tester.pumpAndSettle();
      final lastBid = find.widgetWithText(FilledButton, '$bid bieten');
      await tester.ensureVisible(lastBid);
      await tester.pumpAndSettle();
      expect(lastBid.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      vm.dispose();
    },
  );
}

Future<void> showTable(
  WidgetTester tester,
  GameViewModel vm,
  LocalizationService loc,
  Size viewport, {
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = viewport;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: loc,
      child: MaterialApp(
        theme: ArcanaTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: vm,
            builder: (context, _) => LiveTable(
              vm: vm,
              loc: loc,
              onShowScoreboard: () {},
              onRestart: () {},
              onLeave: () {},
              onShowRules: () {},
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> pumpUntil(WidgetTester tester, bool Function() condition) async {
  for (var step = 0; step < 60 && !condition(); step++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(condition(), isTrue);
}
