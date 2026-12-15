import 'dart:math';

import 'package:arcana/models/enums.dart';
import 'package:arcana/screens/game_screen.dart';
import 'package:arcana/services/game_service.dart';
import 'package:arcana/services/localization_service.dart';
import 'package:arcana/theme/arcana_theme.dart';
import 'package:arcana/viewmodels/game_viewmodel.dart';
import 'package:arcana/widgets/live_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'the lobby restores a match and the table respects lifecycle and pace',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final lifecycle = tester.binding;
      lifecycle.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final prior = GameViewModel(gameService: GameService(random: Random(44)));
      prior.startGame(2, 'Adair', MatchLength.quick);
      prior.setTrumpColor(CardColor.NATURE);
      prior.dispose();
      await tester.pump();

      final vm = GameViewModel();
      final loc = LocalizationService();
      addTearDown(vm.dispose);
      addTearDown(loc.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: vm),
            ChangeNotifierProvider.value(value: loc),
          ],
          child: MaterialApp(theme: ArcanaTheme.dark, home: const GameScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue match'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.byType(LiveTable), findsOneWidget);
      expect(vm.matchLength, MatchLength.quick);
      expect(vm.username, 'Adair');
      final bot = vm.gameState.currentPlayer;

      lifecycle.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      lifecycle.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      lifecycle.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 1));
      expect(bot.hasBid, false);
      lifecycle.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      lifecycle.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      lifecycle.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      await tester.tap(find.byTooltip('Regular bot pace'));
      await tester.pump(const Duration(milliseconds: 90));
      expect(find.byTooltip('Fast bot pace'), findsOneWidget);
      expect(bot.hasBid, true);

      await tester.tap(find.byTooltip('Back to lobby'));
      await tester.pumpAndSettle();
      expect(find.text('Continue match'), findsOneWidget);
      expect(find.byType(LiveTable), findsNothing);
    },
  );
}
