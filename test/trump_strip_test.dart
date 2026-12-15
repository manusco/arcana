import 'dart:math';

import 'package:arcana/models/card.dart' as game;
import 'package:arcana/models/enums.dart';
import 'package:arcana/services/game_service.dart';
import 'package:arcana/services/localization_service.dart';
import 'package:arcana/theme/arcana_theme.dart';
import 'package:arcana/viewmodels/game_viewmodel.dart';
import 'package:arcana/widgets/card_widget.dart';
import 'package:arcana/widgets/live_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _trumpArea = find.byKey(const ValueKey('trump-area'));

Finder _inTrump(Finder finder) =>
    find.descendant(of: _trumpArea, matching: finder);

game.Card _card(String id) =>
    GameService.createDeck().firstWhere((card) => card.id == id);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a named trump shows a large pip and the revealed card', (
    tester,
  ) async {
    final reveal = _card('BLOOD_7');
    await _showTrump(tester, reveal: reveal, size: const Size(1100, 720));

    expect(_inTrump(find.text('Trump')), findsOneWidget);
    final name = _inTrump(find.text('Blood'));
    expect(tester.widget<Text>(name).style?.fontWeight, FontWeight.w800);
    expect(
      _inTrump(
        find.byWidgetPredicate((widget) {
          return widget is SuitPip &&
              widget.suit == CardColor.BLOOD &&
              widget.size >= 28 &&
              widget.size <= 32;
        }),
      ),
      findsOneWidget,
    );
    final card = tester.widget<CardWidget>(_inTrump(find.byType(CardWidget)));
    expect(card.card, reveal);
    expect(card.onTap, isNull);
  });

  testWidgets('Shadow and a full deal distinguish no trump on a phone', (
    tester,
  ) async {
    final reveal = _card('SHADOW_0');
    await _showTrump(tester, reveal: reveal, size: const Size(320, 640));
    expect(_inTrump(find.text('No trump')), findsOneWidget);
    expect(
      tester.widget<CardWidget>(_inTrump(find.byType(CardWidget))).card,
      reveal,
    );

    await _showTrump(
      tester,
      locale: 'de',
      size: const Size(320, 640),
      textScale: 1.65,
    );
    expect(_inTrump(find.text('Kein Trumpf')), findsOneWidget);
    expect(_inTrump(find.byType(CardWidget)), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a German choice stays clear with large text and no motion', (
    tester,
  ) async {
    final reveal = _card('ARCANUM_0');
    final vm = await _showTrump(
      tester,
      reveal: reveal,
      locale: 'de',
      size: const Size(320, 520),
      textScale: 1.65,
      reducedMotion: true,
    );
    expect(_inTrump(find.text('Trumpf wählen')), findsOneWidget);
    expect(
      tester.widget<CardWidget>(_inTrump(find.byType(CardWidget))).card,
      reveal,
    );
    expect(_inTrump(find.byType(TweenAnimationBuilder<double>)), findsNothing);

    vm.setTrumpColor(CardColor.NATURE);
    vm.setTableActive(false);
    await tester.pump();
    expect(_inTrump(find.text('Natur')), findsOneWidget);
    expect(_inTrump(find.text('Trumpf wählen')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a revealed card gently settles at motion defaults', (
    tester,
  ) async {
    await _showTrump(tester, reveal: _card('NATURE_7'));
    final revealOpacity = _inTrump(
      find.byWidgetPredicate(
        (widget) => widget is Opacity && widget.opacity < 1,
      ),
    );
    expect(revealOpacity, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 220));
    expect(revealOpacity, findsNothing);
  });
}

Future<GameViewModel> _showTrump(
  WidgetTester tester, {
  game.Card? reveal,
  String locale = 'en',
  Size size = const Size(390, 844),
  double textScale = 1,
  bool reducedMotion = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final preferences = await SharedPreferences.getInstance();
  await preferences.setString('language_code', locale);
  final loc = LocalizationService();
  await loc.changeLocale(locale);
  final vm = GameViewModel(gameService: _RevealService(reveal))
    ..startGame(2, null, MatchLength.quick)
    ..setTableActive(reveal?.type == CardType.ARCANUM);
  addTearDown(loc.dispose);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: loc,
      child: MaterialApp(
        theme: ArcanaTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: reducedMotion,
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
            ),
          ),
        ),
      ),
    ),
  );
  return vm;
}

class _RevealService extends GameService {
  _RevealService(this.reveal) : super(random: Random(4));

  final game.Card? reveal;

  @override
  void startRound() {
    super.startRound();
    gameState.trumpCard = reveal;
    gameState.trumpColor = switch (reveal?.type) {
      CardType.ARCANUM => null,
      CardType.NUMBER => reveal!.color,
      _ => CardColor.NONE,
    };
  }
}
