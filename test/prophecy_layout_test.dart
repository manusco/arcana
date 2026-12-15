import 'dart:math';

import 'package:arcana/models/enums.dart';
import 'package:arcana/services/game_service.dart';
import 'package:arcana/services/localization_service.dart';
import 'package:arcana/theme/arcana_theme.dart';
import 'package:arcana/viewmodels/game_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    final seventh = find.byKey(const ValueKey('bid-7'));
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

  testWidgets('a 390-pixel phone shows all 31 targets and bids 30 in one tap', (
    tester,
  ) async {
    final (vm, loc) = await openBid(tester, 30, const Size(390, 844));
    final handTop = tester.getTopLeft(find.text('Your hand · 30')).dy;
    for (var bid = 0; bid <= 30; bid++) {
      final button = find.byKey(ValueKey('bid-$bid'));
      expect(button, findsOneWidget);
      final rect = tester.getRect(button);
      expect(rect.height, greaterThanOrEqualTo(44));
      expect(rect.width, greaterThanOrEqualTo(44));
      expect(rect.right, lessThanOrEqualTo(390));
      expect(rect.bottom, lessThan(handTop));
    }
    expect(find.byType(TextField), findsNothing);
    expect(horizontalPanels(), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('bid-30')));
    await tester.pumpAndSettle();
    expect(vm.gameState.players.first.predictedTricks, 30);
    expect(vm.gameState.players.first.hasBid, isTrue);
    expect(tester.takeException(), isNull);
    await closeTable(tester, vm, loc);
  });

  testWidgets(
    'a tight phone exposes the maximum directly and other bids by range',
    (tester) async {
      final (vm, loc) = await openBid(tester, 30, const Size(320, 640));
      final maximum = find.byKey(const ValueKey('bid-30'));
      final range = find.byKey(const ValueKey('bid-range-20'));
      final chosen = vm.bidOptions.firstWhere(
        (value) => value >= 20 && value < 30,
      );

      expect(maximum, findsOneWidget);
      expect(tester.widget<FilledButton>(maximum).onPressed, isNotNull);
      expect(
        maximum.hitTestable(),
        findsOneWidget,
        reason:
            'Max at ${tester.getRect(maximum)} hand at ${tester.getRect(find.text('Your hand · 30'))}',
      );
      expect(range.hitTestable(), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(horizontalPanels(), findsOneWidget);
      expect(find.text('Your hand · 30').hitTestable(), findsOneWidget);

      await tester.tap(range);
      await tester.pumpAndSettle();
      expect(vm.gameState.players.first.hasBid, isFalse);
      final number = find.byKey(ValueKey('bid-$chosen'));
      expect(number.hitTestable(), findsOneWidget);
      await tester.tap(number);
      await tester.pumpAndSettle();
      expect(vm.gameState.players.first.predictedTricks, chosen);
      expect(vm.gameState.players.first.hasBid, isTrue);
      expect(tester.takeException(), isNull);
      await closeTable(tester, vm, loc);
    },
  );

  testWidgets('large German text keeps the restricted number disabled', (
    tester,
  ) async {
    final (vm, loc) = await openBid(
      tester,
      30,
      const Size(320, 640),
      locale: 'de',
      textScale: 2,
    );
    final forbidden = List.generate(
      31,
      (index) => index,
    ).firstWhere((value) => !vm.bidOptions.contains(value));
    final start = (forbidden ~/ 10) * 10;
    if (forbidden < 30) {
      final range = find.byKey(ValueKey('bid-range-$start'));
      await tester.ensureVisible(range);
      await tester.tap(range);
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('Mit $forbidden wäre'), findsOneWidget);
    final disabled = find.byKey(ValueKey('bid-$forbidden'));
    expect(tester.widget<FilledButton>(disabled).onPressed, isNull);
    expect(find.text('Deine Hand · 30').hitTestable(), findsOneWidget);
    expect(horizontalPanels(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closeTable(tester, vm, loc);
  });

  testWidgets('grouped bid controls support keyboard selection', (
    tester,
  ) async {
    final (vm, loc) = await openBid(tester, 30, const Size(320, 640));
    const rangeKey = ValueKey('bid-range-10');
    final range = find.byKey(rangeKey);
    expect(find.byTooltip('Show bids from 10 to 19'), findsOneWidget);
    expect(tester.getSize(range).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(range).height, greaterThanOrEqualTo(44));

    await focusNext<ChoiceChip>(tester, rangeKey);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    final selected = tester.widget<ChoiceChip>(range);
    expect(selected.selected, isTrue);
    final selectedFill =
        selected.selectedColor ??
        Theme.of(tester.element(range)).chipTheme.selectedColor!;
    final background = Color.alphaBlend(selectedFill, ArcanaTheme.raised);
    final foreground = selected.labelStyle?.color;
    expect(foreground, isNotNull);
    expect(
      (foreground!.computeLuminance() + .05) /
          (background.computeLuminance() + .05),
      greaterThanOrEqualTo(4.5),
    );
    expect(vm.gameState.players.first.hasBid, isFalse);

    final bid = vm.bidOptions.firstWhere((value) => value >= 10 && value < 20);
    await focusNext<FilledButton>(tester, ValueKey('bid-$bid'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(vm.gameState.players.first.predictedTricks, bid);
    expect(vm.gameState.players.first.hasBid, isTrue);
    await closeTable(tester, vm, loc);
  });
}

Future<void> focusNext<T extends Widget>(WidgetTester tester, Key key) async {
  Key? focusedKey() => FocusManager.instance.primaryFocus?.context
      ?.findAncestorWidgetOfExactType<T>()
      ?.key;
  for (var attempt = 0; attempt < 18 && focusedKey() != key; attempt++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
  }
  expect(focusedKey(), key);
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
