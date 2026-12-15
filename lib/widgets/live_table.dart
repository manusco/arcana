import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/card.dart' as game;
import '../models/enums.dart';
import '../models/game_state.dart';
import '../services/localization_service.dart';
import '../theme/arcana_theme.dart';
import '../viewmodels/game_viewmodel.dart';
import 'card_widget.dart';
import 'player_widget.dart';
import 'table_copy.dart';

class LiveTable extends StatelessWidget {
  const LiveTable({
    super.key,
    required this.vm,
    required this.loc,
    required this.onShowScoreboard,
    required this.onRestart,
    required this.onLeave,
    this.onShowRules,
  });

  final GameViewModel vm;
  final LocalizationService loc;
  final VoidCallback onShowScoreboard;
  final VoidCallback onRestart;
  final VoidCallback onLeave;
  final VoidCallback? onShowRules;

  @override
  Widget build(BuildContext context) {
    final state = vm.gameState;
    if (state.players.isEmpty) return const SizedBox.shrink();

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -.2),
          radius: 1.15,
          colors: [Color(0xFF271C37), ArcanaTheme.voidInk],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1320),
            child: LayoutBuilder(
              builder: (context, size) {
                final compact = size.maxWidth < 760;
                final short = size.maxHeight < 515;
                final edge = compact ? 12.0 : 24.0;
                final roundOver = vm.phase == GamePhase.ROUND_OVER;
                return Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        edge,
                        short ? 0 : 6,
                        edge,
                        0,
                      ),
                      child: _TableHeader(
                        vm: vm,
                        loc: loc,
                        onShowScoreboard: onShowScoreboard,
                        onRestart: onRestart,
                        onLeave: onLeave,
                        onShowRules: onShowRules,
                        compact: compact,
                      ),
                    ),
                    Expanded(
                      child: Scrollbar(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(edge, 5, edge, 10),
                          child: roundOver
                              ? _RoundReceipt(vm: vm, loc: loc)
                              : Column(
                                  children: [
                                    _RoundStrip(vm: vm, loc: loc),
                                    const SizedBox(height: 8),
                                    if (compact) ...[
                                      _TrickBoard(
                                        vm: vm,
                                        loc: loc,
                                        compact: true,
                                        height: ((size.maxHeight - 460) * .63)
                                            .clamp(short ? 104 : 108, 285),
                                      ),
                                      const SizedBox(height: 6),
                                      _DecisionPanel(
                                        vm: vm,
                                        loc: loc,
                                        short: short,
                                      ),
                                    ] else
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: _TrickBoard(
                                              vm: vm,
                                              loc: loc,
                                              compact: false,
                                              height: (size.maxHeight - 350)
                                                  .clamp(150, 400),
                                            ),
                                          ),
                                          const SizedBox(width: 14),
                                          SizedBox(
                                            width: size.maxWidth >= 1050
                                                ? 328
                                                : 270,
                                            child: _DecisionPanel(
                                              vm: vm,
                                              loc: loc,
                                              short: short,
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                    if (!roundOver && vm.phase != GamePhase.GAME_OVER)
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          edge,
                          0,
                          edge,
                          short ? 3 : 8,
                        ),
                        child: _HandDock(
                          key: ObjectKey(state.players.first),
                          vm: vm,
                          loc: loc,
                          short: short,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader({
    required this.vm,
    required this.loc,
    required this.onShowScoreboard,
    required this.onRestart,
    required this.onLeave,
    required this.onShowRules,
    required this.compact,
  });

  final GameViewModel vm;
  final LocalizationService loc;
  final VoidCallback onShowScoreboard;
  final VoidCallback onRestart;
  final VoidCallback onLeave;
  final VoidCallback? onShowRules;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              'Arcana',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: ArcanaTheme.gold,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ),
        if (onShowRules != null)
          IconButton(
            tooltip: loc.translate('how_to_play_title'),
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: onShowRules,
          ),
        IconButton(
          tooltip: loc.translate('scoreboard_title'),
          icon: const Icon(Icons.leaderboard_outlined),
          onPressed: onShowScoreboard,
        ),
        if (compact)
          PopupMenuButton<VoidCallback>(
            tooltip: loc.table('table_menu'),
            onSelected: (action) => action(),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: () => vm.setFastPace(!vm.fastPace),
                child: Text(
                  loc.table(vm.fastPace ? 'choose_regular' : 'choose_fast'),
                ),
              ),
              PopupMenuItem(
                value: onRestart,
                child: Text(loc.translate('restart_tooltip')),
              ),
              PopupMenuItem(
                value: onLeave,
                child: Text(loc.table('back_to_lobby')),
              ),
            ],
          )
        else ...[
          IconButton(
            tooltip: loc.table(vm.fastPace ? 'pace_fast' : 'pace_regular'),
            isSelected: vm.fastPace,
            selectedIcon: const Icon(Icons.fast_forward),
            icon: const Icon(Icons.fast_forward_outlined),
            onPressed: () => vm.setFastPace(!vm.fastPace),
          ),
          IconButton(
            tooltip: loc.translate('restart_tooltip'),
            icon: const Icon(Icons.restart_alt),
            onPressed: onRestart,
          ),
          IconButton(
            tooltip: loc.table('back_to_lobby'),
            icon: const Icon(Icons.home_outlined),
            onPressed: onLeave,
          ),
        ],
      ],
    );
  }
}

class _RoundStrip extends StatelessWidget {
  const _RoundStrip({required this.vm, required this.loc});

  final GameViewModel vm;
  final LocalizationService loc;

  @override
  Widget build(BuildContext context) {
    final state = vm.gameState;
    final trump = state.trumpColor;
    final namedSuit = trump != null && trump != CardColor.NONE;
    final trumpPending = _needsTrump(vm);
    final trumpName = namedSuit
        ? trump.localized(loc)
        : loc.table(trumpPending ? 'trump_pending' : 'no_trump');
    final trumpDetail = state.trumpCard == null
        ? loc.table('full_deal')
        : state.trumpCard?.type == CardType.SHADOW
        ? loc.table('shadow_trump')
        : cardLabel(state.trumpCard!, loc);
    return Container(
      alignment: Alignment.centerLeft,
      decoration: _panelDecoration(),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Wrap(
        spacing: 16,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _MetaLabel(
            icon: Icons.layers_outlined,
            label: loc.table('round', {
              'round': state.round,
              'total': vm.totalRounds,
            }),
          ),
          Tooltip(
            message: trumpDetail,
            child: _MetaLabel(
              pip: namedSuit ? trump.pip : null,
              pipColor: namedSuit ? trump.glow : null,
              icon: Icons.auto_awesome_outlined,
              label: namedSuit
                  ? "${loc.translate('trump_label')} · $trumpName"
                  : trumpName,
            ),
          ),
          if (vm.phase == GamePhase.PLAYING ||
              vm.phase == GamePhase.TRICK_RESOLVING)
            _MetaLabel(
              icon: Icons.timelapse,
              label: loc.table('tricks_left', {'count': vm.tricksRemaining}),
            ),
        ],
      ),
    );
  }
}

class _MetaLabel extends StatelessWidget {
  const _MetaLabel({
    required this.icon,
    required this.label,
    this.pip,
    this.pipColor,
  });

  final IconData icon;
  final String label;
  final String? pip;
  final Color? pipColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (pip case final symbol?)
          Text(
            symbol,
            style: TextStyle(color: pipColor, fontSize: 17, height: 1),
          )
        else
          Icon(icon, size: 15, color: ArcanaTheme.gold),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: ArcanaTheme.parchment),
          ),
        ),
      ],
    );
  }
}

class _TrickBoard extends StatelessWidget {
  const _TrickBoard({
    required this.vm,
    required this.loc,
    required this.compact,
    required this.height,
  });

  final GameViewModel vm;
  final LocalizationService loc;
  final bool compact;
  final double height;

  @override
  Widget build(BuildContext context) {
    final state = vm.gameState;
    final resolving = vm.trickResolution;
    final played = state.currentTrick;
    final winning = resolving?.winningCard.id;
    final leading = resolving == null && played.length > 1
        ? vm.provisionalWinner?.card.id
        : null;
    final playNumber = math.max(1, state.round - vm.tricksRemaining + 1);
    final active =
        vm.phase == GamePhase.BIDDING || vm.phase == GamePhase.PLAYING;
    final padding = compact ? 7.0 : 12.0;

    return DecoratedBox(
      decoration: _panelDecoration(color: const Color(0xFF1B1428), radius: 16),
      child: Padding(
        padding: EdgeInsets.all(padding),
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, area) {
                final seatCount = state.players.length - 1;
                final textScale =
                    MediaQuery.textScalerOf(context).scale(14) / 14;
                final columns = math.max(
                  1,
                  math.min(
                    seatCount,
                    (area.maxWidth / (51 * textScale)).floor(),
                  ),
                );
                final seatWidth = math.min(
                  compact ? 150.0 : 168.0,
                  (area.maxWidth - 5 * (columns - 1)) / columns,
                );
                return Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  alignment: WrapAlignment.center,
                  children: [
                    for (var index = 1; index < state.players.length; index++)
                      SizedBox(
                        width: seatWidth,
                        child: PlayerWidget(
                          player: state.players[index],
                          isCurrentPlayer:
                              active && state.currentPlayerIndex == index,
                          isDealer: state.dealerIndex == index,
                          compact: compact,
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 4),
            if (vm.phase == GamePhase.PLAYING ||
                vm.phase == GamePhase.TRICK_RESOLVING)
              Text(
                loc.table('trick_progress', {
                  'trick': playNumber,
                  'round': state.round,
                }),
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(color: ArcanaTheme.mist),
              ),
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: height,
                minWidth: double.infinity,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: CustomPaint(painter: _TableEngraving()),
                      ),
                    ),
                  ),
                  if (played.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            vm.phase == GamePhase.BIDDING
                                ? Icons.visibility_outlined
                                : Icons.auto_awesome_outlined,
                            color: ArcanaTheme.gold,
                            size: compact ? 27 : 42,
                          ),
                          if (vm.phase == GamePhase.PLAYING) ...[
                            const SizedBox(height: 4),
                            Text(
                              loc.table('waiting_to_lead'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: ArcanaTheme.mist),
                            ),
                          ],
                        ],
                      ),
                    )
                  else
                    _PlayedCards(
                      cards: played,
                      vm: vm,
                      loc: loc,
                      compact: compact,
                      winnerId: winning,
                      leaderId: leading,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayedCards extends StatelessWidget {
  const _PlayedCards({
    required this.cards,
    required this.vm,
    required this.loc,
    required this.compact,
    this.winnerId,
    this.leaderId,
    this.animate = true,
  });

  final List<PlayedCard> cards;
  final GameViewModel vm;
  final LocalizationService loc;
  final bool compact;
  final String? winnerId;
  final String? leaderId;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme;
    final reduced = MediaQuery.disableAnimationsOf(context) || !animate;
    final state = vm.gameState;

    return LayoutBuilder(
      builder: (context, area) {
        final maxSlot = compact ? 76.0 : 108.0;
        final slot = math.min(
          maxSlot,
          (area.maxWidth - 4 * (cards.length - 1)) / cards.length,
        );
        final cardWidth = math.min(compact ? 60.0 : 81.0, slot - 6);
        final playing = [
          for (final (order, play) in cards.indexed)
            Builder(
              key: ValueKey(play.card.id),
              builder: (context) {
                final playerIndex = state.players.indexWhere(
                  (player) => player.id == play.playerId,
                );
                final playerName = playerIndex == 0
                    ? loc.table('you')
                    : state.players[playerIndex].name;
                final won = play.card.id == winnerId;
                final leads = play.card.id == leaderId;
                final card = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        CardWidget(
                          card: play.card,
                          width: cardWidth,
                          height: cardWidth * 1.43,
                          isSelected: won,
                        ),
                        if (won || leads)
                          Positioned(
                            top: -5,
                            right: -4,
                            child: Tooltip(
                              message: loc.table(
                                won ? 'winning_card' : 'leading_card',
                              ),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: won
                                      ? ArcanaTheme.gold
                                      : ArcanaTheme.raised,
                                  border: Border.all(color: ArcanaTheme.gold),
                                  shape: BoxShape.circle,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(3),
                                  child: Icon(
                                    won
                                        ? Icons.star_rounded
                                        : Icons.arrow_upward_rounded,
                                    size: 12,
                                    color: won
                                        ? ArcanaTheme.voidInk
                                        : ArcanaTheme.gold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      playerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textStyle.labelSmall?.copyWith(
                        color: won ? ArcanaTheme.gold : ArcanaTheme.mist,
                        fontWeight: won ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ],
                );
                return SizedBox(
                  width: slot,
                  child: reduced
                      ? card
                      : TweenAnimationBuilder<double>(
                          key: ValueKey(play.card.id),
                          tween: Tween(begin: 0, end: 1),
                          duration: Duration(
                            milliseconds: vm.fastPace ? 135 : 275,
                          ),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, child) {
                            final start = playerIndex == 0
                                ? const Offset(0, 29)
                                : Offset(order.isEven ? -14 : 14, -24);
                            return Opacity(
                              opacity: .35 + .65 * value,
                              child: Transform.translate(
                                offset: start * (1 - value),
                                child: child,
                              ),
                            );
                          },
                          child: card,
                        ),
                );
              },
            ),
        ];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 4,
            children: playing,
          ),
        );
      },
    );
  }
}

class _TableEngraving extends CustomPainter {
  const _TableEngraving();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.height * .47, size.width * .31);
    final brush = Paint()
      ..color = ArcanaTheme.gold.withValues(alpha: .14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (final factor in [.59, .87, 1.0]) {
      canvas.drawCircle(center, radius * factor, brush);
    }
    for (var step = 0; step < 24; step++) {
      final angle = math.pi * step / 12;
      final ray = Offset(math.cos(angle), math.sin(angle));
      final long = step % 6 == 0;
      canvas.drawLine(
        center + ray * radius * (long ? .88 : .95),
        center + ray * radius,
        brush,
      );
    }
    final diamond = Path()
      ..moveTo(center.dx, center.dy - radius * .62)
      ..lineTo(center.dx + radius * .63, center.dy)
      ..lineTo(center.dx, center.dy + radius * .62)
      ..lineTo(center.dx - radius * .63, center.dy)
      ..close();
    canvas.drawPath(diamond, brush);
  }

  @override
  bool shouldRepaint(_TableEngraving oldDelegate) => false;
}

bool _needsTrump(GameViewModel vm) =>
    vm.phase == GamePhase.SETUP &&
    vm.gameState.dealerIndex == 0 &&
    vm.gameState.trumpCard?.type == CardType.ARCANUM &&
    vm.gameState.trumpColor == null;

BoxDecoration _panelDecoration({
  Color color = ArcanaTheme.surface,
  Color border = ArcanaTheme.line,
  double radius = 11,
}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: border),
);

void _tapFeedback() {
  HapticFeedback.selectionClick();
  SystemSound.play(SystemSoundType.click);
}

class _DecisionPanel extends StatelessWidget {
  const _DecisionPanel({
    required this.vm,
    required this.loc,
    required this.short,
  });

  final GameViewModel vm;
  final LocalizationService loc;
  final bool short;

  @override
  Widget build(BuildContext context) {
    final state = vm.gameState;
    final humanTurn = state.currentPlayerIndex == 0;
    final resolution = vm.trickResolution;
    final choosingTrump = _needsTrump(vm);
    final bidding = vm.phase == GamePhase.BIDDING && humanTurn;
    final followSuit = vm.requiredFollowSuit;
    final (header, detail, glyph) = switch (vm.phase) {
      GamePhase.SETUP when choosingTrump => (
        loc.translate('choose_trump'),
        loc.table('arcanum_trump'),
        Icons.auto_awesome_outlined,
      ),
      GamePhase.SETUP => (loc.table('setting_up'), null, Icons.layers_outlined),
      GamePhase.BIDDING when bidding => (
        loc.table('make_prophecy'),
        loc.table(state.round == 1 ? 'bid_explainer' : 'bid_brief'),
        Icons.visibility_outlined,
      ),
      GamePhase.BIDDING => (
        loc.table('bid_wait', {'player': state.currentPlayer.name}),
        null,
        Icons.visibility_outlined,
      ),
      GamePhase.PLAYING when humanTurn => (
        loc.table('play_prompt'),
        followSuit != null
            ? loc.table('follow_prompt', {'suit': followSuit.localized(loc)})
            : loc.table(
                state.currentTrick.isEmpty ? 'lead_prompt' : 'free_prompt',
              ),
        Icons.touch_app_outlined,
      ),
      GamePhase.PLAYING => (
        loc.table('play_wait', {'player': state.currentPlayer.name}),
        null,
        Icons.timelapse,
      ),
      GamePhase.TRICK_RESOLVING when resolution != null => (
        _trickWinner(vm, loc, resolution),
        _winExplanation(loc, resolution),
        Icons.stars_outlined,
      ),
      _ => (vm.statusMessage ?? '', null, Icons.auto_awesome_outlined),
    };
    final isActive =
        choosingTrump || bidding || vm.phase == GamePhase.PLAYING && humanTurn;
    final biddingTotal = state.players.fold(
      0,
      (total, player) => total + (player.hasBid ? player.predictedTricks : 0),
    );
    final lastTrick = vm.lastTrick;
    final theme = Theme.of(context).textTheme;
    final reduced = MediaQuery.disableAnimationsOf(context);

    return AnimatedContainer(
      duration: reduced ? Duration.zero : const Duration(milliseconds: 145),
      decoration: _panelDecoration(
        border: isActive || resolution != null
            ? ArcanaTheme.gold
            : ArcanaTheme.line,
        color: isActive ? ArcanaTheme.raised : ArcanaTheme.surface,
      ),
      padding: EdgeInsets.all(short ? 9 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(glyph, color: ArcanaTheme.gold, size: 19),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        header,
                        style: theme.titleMedium?.copyWith(
                          color: isActive || resolution != null
                              ? ArcanaTheme.gold
                              : ArcanaTheme.parchment,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (detail != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    style: theme.bodyMedium?.copyWith(color: ArcanaTheme.mist),
                  ),
                ],
              ],
            ),
          ),
          if (vm.phase == GamePhase.BIDDING) ...[
            const SizedBox(height: 6),
            Text(
              loc.table('bids_total', {
                'bid': biddingTotal,
                'tricks': state.round,
              }),
              style: theme.labelMedium?.copyWith(color: ArcanaTheme.parchment),
            ),
          ],
          if (choosingTrump) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final suit in CardColor.values.where(
                  (color) => color != CardColor.NONE,
                ))
                  OutlinedButton.icon(
                    icon: Text(
                      suit.pip,
                      style: TextStyle(color: suit.glow, fontSize: 18),
                    ),
                    label: Text(suit.localized(loc)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 8,
                      ),
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () {
                      _tapFeedback();
                      vm.setTrumpColor(suit);
                    },
                  ),
              ],
            ),
          ],
          if (bidding) ...[
            const SizedBox(height: 7),
            _BidChoices(vm: vm, loc: loc),
          ],
          if (lastTrick != null && resolution == null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => _showLastTrick(context, vm, loc, lastTrick),
                icon: const Icon(Icons.history, size: 18),
                label: Text(loc.table('last_trick')),
              ),
            ),
        ],
      ),
    );
  }
}

void _showLastTrick(
  BuildContext context,
  GameViewModel vm,
  LocalizationService loc,
  TrickResolution trick,
) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(loc.table('last_trick')),
      content: SizedBox(
        width: 475,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _trickWinner(vm, loc, trick),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(_winExplanation(loc, trick)),
              const SizedBox(height: 6),
              _PlayedCards(
                cards: trick.cards,
                winnerId: trick.winningCard.id,
                vm: vm,
                loc: loc,
                compact: MediaQuery.sizeOf(context).width < 560,
                animate: false,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(loc.translate('close')),
        ),
      ],
    ),
  );
}

String _trickWinner(
  GameViewModel vm,
  LocalizationService loc,
  TrickResolution trick,
) {
  final state = vm.gameState;
  final playerIndex = state.players.indexWhere(
    (player) => player.id == trick.winnerId,
  );
  return playerIndex <= 0
      ? loc.table('human_trick_winner')
      : loc.table('trick_winner', {'player': state.players[playerIndex].name});
}

String _winExplanation(LocalizationService loc, TrickResolution trick) =>
    loc.table(switch (trick.reason) {
      TrickWinReason.firstArcanum => 'first_arcanum',
      TrickWinReason.highestTrump => 'highest_trump',
      TrickWinReason.highestLead => 'highest_lead',
      TrickWinReason.firstShadow => 'first_shadow',
    });

class _BidChoices extends StatefulWidget {
  const _BidChoices({required this.vm, required this.loc});

  final GameViewModel vm;
  final LocalizationService loc;

  @override
  State<_BidChoices> createState() => _BidChoicesState();
}

class _BidChoicesState extends State<_BidChoices> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = widget.loc;
    final vm = widget.vm;
    final values = List<int>.generate(vm.gameState.round + 1, (index) => index);
    final legal = vm.bidOptions.toSet();
    final disabled = values.where((bid) => !legal.contains(bid)).firstOrNull;
    final buttons = [
      for (final bid in values)
        Tooltip(
          message: loc.table('choose_bid', {'bid': bid}),
          child: SizedBox(
            width: 48,
            height: 48,
            child: FilledButton.tonal(
              key: ValueKey('bid-$bid'),
              style: FilledButton.styleFrom(
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              onPressed: legal.contains(bid)
                  ? () {
                      _tapFeedback();
                      vm.submitBid(bid);
                    }
                  : null,
              child: Text('$bid'),
            ),
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (disabled != null) ...[
          Text(
            loc.table('hook_rule', {'bid': disabled}),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: ArcanaTheme.mist),
          ),
          const SizedBox(height: 6),
        ],
        LayoutBuilder(
          builder: (context, area) {
            if (area.maxWidth >= values.length * 52 - 4 || values.length <= 8) {
              return Wrap(spacing: 4, runSpacing: 4, children: buttons);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loc.table('show_bid_choices'),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 3),
                ScrollConfiguration(
                  behavior: const _HorizontalScroll(),
                  child: Scrollbar(
                    controller: _scroll,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: _scroll,
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Row(spacing: 4, children: buttons),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _HandDock extends StatefulWidget {
  const _HandDock({
    super.key,
    required this.vm,
    required this.loc,
    required this.short,
  });

  final GameViewModel vm;
  final LocalizationService loc;
  final bool short;

  @override
  State<_HandDock> createState() => _HandDockState();
}

class _HandDockState extends State<_HandDock>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  late final AnimationController _deal;
  late int _round;

  @override
  void initState() {
    super.initState();
    _round = widget.vm.gameState.round;
    _deal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    )..forward();
  }

  @override
  void didUpdateWidget(covariant _HandDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_round != widget.vm.gameState.round) {
      _round = widget.vm.gameState.round;
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _deal.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _deal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final loc = widget.loc;
    final human = vm.gameState.players.first;
    final hand = human.hand;
    final bid = human.predictedTricks;
    final won = human.wonTricks;
    final deficit = bid - won;
    final impossible = deficit < 0 || deficit > vm.tricksRemaining;
    final goal = !human.hasBid
        ? loc.table('pending_bid')
        : impossible
        ? loc.table('target_missed')
        : deficit == 0
        ? loc.table('exact_now')
        : loc.table('target_in_reach', {'count': deficit});
    final playTurn =
        vm.phase == GamePhase.PLAYING && vm.gameState.currentPlayerIndex == 0;
    final textStyle = Theme.of(context).textTheme;
    final reduced = MediaQuery.disableAnimationsOf(context) || vm.fastPace;
    final meaningful = human.hasBid
        ? loc.table('bid_progress', {'won': won, 'bid': bid})
        : loc.table('prophecy');

    return LayoutBuilder(
      builder: (context, area) {
        final short = widget.short;
        final cardWidth = short
            ? 49.0
            : area.maxWidth < 560
            ? 57.0
            : 73.0;
        final cardHeight = cardWidth * 1.37;
        const spacing = 7.0;
        const padding = 8.0;
        final overflow =
            hand.length * (cardWidth + spacing) - spacing >
            area.maxWidth - 2 * padding;
        return DecoratedBox(
          decoration: _panelDecoration(
            color: ArcanaTheme.surface,
            border: playTurn ? ArcanaTheme.gold : ArcanaTheme.line,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(padding, 5, padding, 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 0,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            loc.table('hand_count', {'count': hand.length}),
                            style: textStyle.labelMedium?.copyWith(
                              color: ArcanaTheme.parchment,
                            ),
                          ),
                          if (overflow)
                            Tooltip(
                              message: loc.table('scroll_hand'),
                              child: const Icon(
                                Icons.swap_horiz_rounded,
                                size: 15,
                                color: ArcanaTheme.mist,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 6,
                        runSpacing: 1,
                        children: [
                          Text(
                            meaningful,
                            style: textStyle.labelMedium?.copyWith(
                              color: ArcanaTheme.gold,
                            ),
                          ),
                          Text(
                            goal,
                            style: textStyle.labelMedium?.copyWith(
                              color: impossible && human.hasBid
                                  ? ArcanaTheme.danger
                                  : human.hasBid && deficit == 0
                                  ? ArcanaTheme.success
                                  : ArcanaTheme.mist,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (hand.isNotEmpty)
                SizedBox(
                  height: cardHeight + 16,
                  child: ScrollConfiguration(
                    behavior: const _HorizontalScroll(),
                    child: Scrollbar(
                      controller: _scroll,
                      thumbVisibility: overflow,
                      child: SingleChildScrollView(
                        controller: _scroll,
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(
                          padding,
                          4,
                          padding,
                          9,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: area.maxWidth - padding * 2,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            spacing: spacing,
                            children: [
                              for (final (index, card) in hand.indexed)
                                _buildCard(
                                  card,
                                  index,
                                  cardWidth,
                                  cardHeight,
                                  playTurn,
                                  reduced,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCard(
    game.Card card,
    int index,
    double width,
    double height,
    bool playTurn,
    bool reduced,
  ) {
    final legal = playTurn && widget.vm.canHumanPlay(card);
    final face = CardWidget(
      card: card,
      width: width,
      height: height,
      unavailable: playTurn && !legal,
      onTap: legal
          ? () {
              _tapFeedback();
              widget.vm.playCard(card);
            }
          : null,
    );
    return KeyedSubtree(
      key: ValueKey(card.id),
      child: reduced
          ? face
          : AnimatedBuilder(
              animation: _deal,
              child: face,
              builder: (context, child) {
                final delay = math.min(index * .048, .32);
                final progress = Interval(
                  delay,
                  1,
                  curve: Curves.easeOutCubic,
                ).transform(_deal.value);
                return Transform.translate(
                  offset: Offset(0, 8 * (1 - progress)),
                  child: Opacity(opacity: .32 + .68 * progress, child: child),
                );
              },
            ),
    );
  }
}

class _HorizontalScroll extends MaterialScrollBehavior {
  const _HorizontalScroll();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    ...super.dragDevices,
    PointerDeviceKind.mouse,
  };

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

class _RoundReceipt extends StatelessWidget {
  const _RoundReceipt({required this.vm, required this.loc});

  final GameViewModel vm;
  final LocalizationService loc;

  @override
  Widget build(BuildContext context) {
    final state = vm.gameState;
    final current = vm.roundResults;
    if (current.isEmpty) return const SizedBox.shrink();
    final human = current.first;
    final hit = human.won == human.predicted;
    final change = hit ? ArcanaTheme.success : ArcanaTheme.danger;
    final finalRound = state.round == vm.totalRounds;
    final typography = Theme.of(context).textTheme;
    final resultHeadline = loc.table(hit ? 'round_hit' : 'round_miss');
    final lastTrick = vm.lastTrick;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 610),
        child: DecoratedBox(
          decoration: _panelDecoration(border: ArcanaTheme.gold, radius: 16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        loc.table('round', {
                          'round': state.round,
                          'total': vm.totalRounds,
                        }),
                        style: typography.labelLarge?.copyWith(
                          color: ArcanaTheme.mist,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Icon(
                        hit ? Icons.verified_outlined : Icons.adjust_rounded,
                        size: 30,
                        color: ArcanaTheme.gold,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        resultHeadline,
                        textAlign: TextAlign.center,
                        style: typography.headlineSmall?.copyWith(
                          color: ArcanaTheme.gold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 3,
                        children: [
                          Text(
                            loc.table('round_detail', {
                              'predicted': human.predicted,
                              'won': human.won,
                            }),
                          ),
                          Text(
                            loc.table('points_delta', {
                              'points': _formatDelta(human.delta),
                            }),
                            style: typography.titleMedium?.copyWith(
                              color: change,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            loc.table('round_total', {'total': human.total}),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                for (final result in current.skip(1))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: DecoratedBox(
                      decoration: _panelDecoration(color: ArcanaTheme.raised),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(result.playerName),
                                  Text(
                                    loc.table('round_detail', {
                                      'predicted': result.predicted,
                                      'won': result.won,
                                    }),
                                    style: typography.bodySmall?.copyWith(
                                      color: ArcanaTheme.mist,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  _formatDelta(result.delta),
                                  style: typography.titleMedium?.copyWith(
                                    color: result.delta >= 0
                                        ? ArcanaTheme.success
                                        : ArcanaTheme.danger,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  loc.table('round_total', {
                                    'total': result.total,
                                  }),
                                  style: typography.bodySmall?.copyWith(
                                    color: ArcanaTheme.mist,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  key: const ValueKey('continue-round'),
                  onPressed: () {
                    _tapFeedback();
                    vm.continueRound();
                  },
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text(
                    loc.table(finalRound ? 'final_results' : 'next_round'),
                  ),
                ),
                if (lastTrick != null)
                  Center(
                    child: TextButton.icon(
                      onPressed: () =>
                          _showLastTrick(context, vm, loc, lastTrick),
                      icon: const Icon(Icons.history, size: 18),
                      label: Text(loc.table('last_trick')),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _formatDelta(int value) => value > 0 ? '+$value' : '$value';
