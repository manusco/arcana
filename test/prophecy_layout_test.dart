import 'dart:math';

import 'package:arcana/models/enums.dart';
import 'package:arcana/services/game_service.dart';
import 'package:arcana/services/localization_service.dart';
import 'package:arcana/viewmodels/game_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'live_table_test.dart' show pumpUntil, showTable;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a tall phone wraps sixteen bid values into three visible rows', (
    tester,
  ) async {
    final (vm, loc) = await openBid(tester, 15, const Size(390, 844));
    final first = find.byKey(const ValueKey('bid-0'));
    final seventh = find.byKey(const ValueKey('bid-6'));
    final last = find.byKey(const ValueKey('bid-15'));

    expect(first.hitTestable(), findsOneWidget);
    expect(last, findsOneWidget);
    expect(
      tester.getBottomLeft(last).dy,
      lessThan(tester.getTopLeft(find.text('Your hand · 15')).dy),
    );
    expect(
      tester.getTopLeft(seventh).dy,
      greaterThan(tester.getTopLeft(first).dy),
    );
    expect(
      tester.getTopLeft(last).dy,
      greaterThan(tester.getTopLeft(seventh).dy),
    );
    expect(horizontalPanels(), findsOneWidget);
    expect(find.text('Your hand · 15').hitTestable(), findsOneWidget);

    await closeTable(tester, vm, loc);
  });

  testWidgets('a tall desktop can show all 31 bid values', (tester) async {
    final (vm, loc) = await openBid(tester, 30, const Size(1280, 900));

    expect(find.byKey(const ValueKey('bid-0')).hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('bid-30')).hitTestable(), findsOneWidget);
    expect(horizontalPanels(), findsOneWidget);

    await closeTable(tester, vm, loc);
  });

  testWidgets('a narrow late bid adjusts and awaits explicit confirmation', (
    tester,
  ) async {
    final (vm, loc) = await openBid(tester, 30, const Size(320, 640));
    final field = find.byType(TextField);
    final confirm = find.byKey(const ValueKey('confirm-bid'));
    final plus = find.byTooltip('Increase bid');
    final minus = find.byTooltip('Decrease bid');
    final legal = vm.bidOptions;
    final forbidden = List.generate(
      31,
      (index) => index,
    ).firstWhere((value) => !legal.contains(value));

    expect(horizontalPanels(), findsOneWidget);
    expect(find.text('Your hand · 30').hitTestable(), findsOneWidget);
    expect(find.textContaining('A bid of $forbidden'), findsOneWidget);

    await tester.ensureVisible(field);
    await tester.tap(plus);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, '${legal.first}');
    await tester.tap(plus);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, '${legal[1]}');
    await tester.tap(minus);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, '${legal.first}');
    expect(vm.gameState.players.first.hasBid, isFalse);

    await tester.enterText(field, '$forbidden');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(find.text('That bid is unavailable.'), findsOneWidget);

    await tester.enterText(field, '31');
    await tester.pumpAndSettle();
    expect(find.text('Enter a number from 0 to 30.'), findsOneWidget);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);

    final chosen = legal.last;
    await tester.enterText(field, '$chosen');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(vm.gameState.players.first.hasBid, isFalse);
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(vm.gameState.players.first.predictedTricks, chosen);
    expect(vm.gameState.players.first.hasBid, isTrue);
    expect(tester.takeException(), isNull);

    await closeTable(tester, vm, loc);
  });

  testWidgets('large German text can edit a late bid with the keyboard open', (
    tester,
  ) async {
    final (vm, loc) = await openBid(
      tester,
      30,
      const Size(360, 780),
      locale: 'de',
      textScale: 1.5,
    );
    final field = find.byType(TextField);
    final confirm = find.byKey(const ValueKey('confirm-bid'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);

    await tester.ensureVisible(field);
    await tester.enterText(field, '${vm.bidOptions.last}');
    await tester.pumpAndSettle();

    expect(find.byTooltip('Gebot erhöhen'), findsOneWidget);
    expect(find.text('${vm.bidOptions.last} bieten'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('Deine Hand · 30')).dy,
      lessThan(480),
    );
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(confirm);
    expect(confirm.hitTestable(), findsOneWidget);

    await closeTable(tester, vm, loc);
  });
}

Finder horizontalPanels() => find.byWidgetPredicate(
  (widget) =>
      widget is SingleChildScrollView &&
      widget.scrollDirection == Axis.horizontal,
);

Future<(GameViewModel, LocalizationService)> openBid(
  WidgetTester tester,
  int round,
  Size viewport, {
  String locale = 'en',
  double textScale = 1,
}) async {
  final service = GameService(random: Random(9));
  final vm = GameViewModel(gameService: service);
  final loc = LocalizationService();
  await loc.changeLocale(locale);
  vm.startGame(2);
  service.gameState.round = round;
  service.startRound();
  service.gameState.trumpColor ??= CardColor.LIGHT;
  await showTable(tester, vm, loc, viewport, textScale: textScale);
  await pumpUntil(tester, () => vm.bidOptions.isNotEmpty);
  await tester.pumpAndSettle();
  return (vm, loc);
}

Future<void> closeTable(
  WidgetTester tester,
  GameViewModel vm,
  LocalizationService loc,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  vm.dispose();
  loc.dispose();
}
