import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../services/localization_service.dart';
import '../services/player_data_files.dart';
import '../viewmodels/game_viewmodel.dart';
import '../widgets/live_table.dart';
import 'arcana_copy.dart';
import 'arcana_dialogs.dart';
import 'arcana_lobby.dart';
import 'arcana_results.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late Future<bool> _savedMatch;
  late final AppLifecycleListener _lifecycle;
  MatchSetup _lastSetup = (
    players: 4,
    name: null,
    length: MatchLength.classic,
    fast: false,
  );
  bool _atTable = false;
  bool _resuming = false;
  bool _openingSetup = false;

  @override
  void initState() {
    super.initState();
    final vm = context.read<GameViewModel>();
    vm.setLocalizationService(context.read<LocalizationService>());
    _savedMatch = vm.hasSavedMatch();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (_atTable) vm.setTableActive(state == AppLifecycleState.resumed);
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _openSetup() async {
    if (_openingSetup) return;
    final vm = context.read<GameViewModel>();
    if (_atTable && vm.checkpointBlocked) return;
    _openingSetup = true;
    final loc = context.read<LocalizationService>();
    try {
      final replacing = await vm.hasSavedMatch().onError((_, _) => false);
      if (!mounted) return;
      final setup = await showArcanaDialog<MatchSetup>(
        context,
        loc,
        arcanaCopy(loc, 'new_match'),
        (_) => MatchSetupForm(
          loc: loc,
          initial: (
            players: _lastSetup.players,
            name: _lastSetup.name,
            length: _lastSetup.length,
            fast: vm.fastPace,
          ),
          replacing: replacing || vm.saveUnavailable,
        ),
      );
      if (!mounted || setup == null) return;
      _lastSetup = setup;
      vm.setFastPace(setup.fast);
      vm.startGame(setup.players, setup.name, setup.length);
      vm.setTableActive(_appInForeground);
      setState(() => _atTable = true);
    } finally {
      _openingSetup = false;
    }
  }

  Future<void> _resume() async {
    if (_resuming) return;
    setState(() => _resuming = true);
    final vm = context.read<GameViewModel>();
    final resumed = await vm.resumeMatch().onError((_, _) => false);
    if (!mounted) return;
    if (resumed) vm.setTableActive(_appInForeground);
    setState(() {
      _resuming = false;
      _atTable = resumed;
      if (resumed) {
        _lastSetup = (
          players: vm.gameState.players.length,
          name: vm.username,
          length: vm.matchLength,
          fast: vm.fastPace,
        );
      } else {
        _savedMatch = vm.hasSavedMatch();
      }
    });
    if (!resumed) {
      final loc = context.read<LocalizationService>();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(arcanaCopy(loc, 'return_failed'))));
    }
  }

  void _returnToLobby() {
    final vm = context.read<GameViewModel>();
    vm.setTableActive(false);
    setState(() {
      _atTable = false;
      _savedMatch = vm.hasSavedMatch();
    });
  }

  bool get _appInForeground {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  void _playAgain() {
    final vm = context.read<GameViewModel>();
    vm.startGame(vm.gameState.players.length, vm.username, vm.matchLength);
  }

  void _showRules() {
    final loc = context.read<LocalizationService>();
    showArcanaDialog<void>(
      context,
      loc,
      arcanaCopy(loc, 'how_to_play'),
      (_) => RulesReference(loc: loc),
    );
  }

  void _showRecords() {
    final loc = context.read<LocalizationService>();
    showArcanaDialog<void>(
      context,
      loc,
      arcanaCopy(loc, 'records'),
      (_) => ClassicRecords(loc: loc),
    );
  }

  void _showHistory({bool withStandings = false}) {
    final vm = context.read<GameViewModel>();
    if (vm.checkpointBlocked) return;
    final loc = context.read<LocalizationService>();
    showArcanaDialog<void>(
      context,
      loc,
      arcanaCopy(loc, withStandings ? 'scores' : 'round_history'),
      (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (withStandings) ...[
            StandingsList(loc: loc, players: vm.gameState.players),
            const SizedBox(height: 18),
            Text(
              arcanaCopy(loc, 'round_history'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
          ],
          RoundHistory(loc: loc, rounds: vm.matchResults),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<GameViewModel>();
    final loc = context.watch<LocalizationService>();
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final checkpointBlocked = _atTable && vm.checkpointBlocked;

    final Widget page;
    if (!_atTable) {
      page = FutureBuilder<bool>(
        key: const ValueKey('lobby'),
        future: _savedMatch,
        builder: (context, snapshot) => ArcanaLobby(
          loc: loc,
          canResume: snapshot.data ?? false,
          resuming: _resuming,
          onResume: _resume,
          onNewMatch: _openSetup,
          onRules: _showRules,
          onRecords: _showRecords,
          onTransfer: kIsWeb && !vm.savePending ? openRecoveryPage : null,
        ),
      );
    } else if (vm.phase == GamePhase.GAME_OVER) {
      page = ArcanaResults(
        key: const ValueKey('results'),
        loc: loc,
        players: vm.gameState.players,
        rounds: vm.matchResults,
        onPlayAgain: _playAgain,
        onLobby: _returnToLobby,
        onHistory: _showHistory,
      );
    } else {
      page = LiveTable(
        key: const ValueKey('table'),
        vm: vm,
        loc: loc,
        onShowScoreboard: () => _showHistory(withStandings: true),
        onRestart: _openSetup,
        onShowRules: _showRules,
        onLeave: _returnToLobby,
      );
    }

    return PopScope(
      canPop: !_atTable,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _atTable) _returnToLobby();
      },
      child: Scaffold(
        bottomNavigationBar:
            !checkpointBlocked && (vm.saveUnavailable || vm.savePending)
            ? ColoredBox(
                color: vm.saveUnavailable
                    ? Theme.of(context).colorScheme.errorContainer
                    : Theme.of(context).colorScheme.surfaceContainer,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        arcanaCopy(
                          loc,
                          vm.saveUnavailable
                              ? 'save_unavailable'
                              : 'saving_match',
                        ),
                        style: TextStyle(
                          color: vm.saveUnavailable
                              ? Theme.of(context).colorScheme.onErrorContainer
                              : Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : null,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Offstage(
              offstage: checkpointBlocked,
              child: ExcludeFocus(
                excluding: checkpointBlocked,
                child: AnimatedSwitcher(
                  duration: reducedMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (current, previous) => Stack(
                    fit: StackFit.expand,
                    children: [
                      for (final fading in previous)
                        IgnorePointer(child: ExcludeSemantics(child: fading)),
                      if (current != null) current,
                    ],
                  ),
                  child: page,
                ),
              ),
            ),
            if (checkpointBlocked)
              Center(
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            arcanaCopy(
                              loc,
                              vm.savePending
                                  ? 'saving_match'
                                  : 'save_unavailable',
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (!vm.savePending)
                          FilledButton(
                            onPressed: vm.retryCheckpoint,
                            child: Text(arcanaCopy(loc, 'retry_save')),
                          ),
                        TextButton(
                          onPressed: _returnToLobby,
                          child: Text(arcanaCopy(loc, 'home')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
