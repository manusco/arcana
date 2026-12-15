import 'package:flutter/material.dart';

import '../models/game_state.dart';
import '../models/player.dart';
import '../services/localization_service.dart';
import '../theme/arcana_theme.dart';
import 'arcana_copy.dart';
import 'arcana_dialogs.dart';

class ArcanaResults extends StatelessWidget {
  const ArcanaResults({
    super.key,
    required this.loc,
    required this.players,
    required this.rounds,
    required this.onPlayAgain,
    required this.onLobby,
    required this.onHistory,
  });

  final LocalizationService loc;
  final List<Player> players;
  final List<RoundResult> rounds;
  final VoidCallback onPlayAgain;
  final VoidCallback onLobby;
  final VoidCallback onHistory;

  String _t(String key) => arcanaCopy(loc, key);

  @override
  Widget build(BuildContext context) {
    final ranked = [...players]..sort((a, b) => b.score.compareTo(a.score));
    final you = ranked.firstWhere((player) => player is HumanPlayer);
    final winners = ranked
        .where((player) => player.score == ranked.first.score)
        .toList();
    final winnerNames = winners
        .map((player) => player is HumanPlayer ? _t('you') : player.name)
        .toList();
    final exact = rounds
        .where(
          (round) => round.scores.any(
            (entry) => entry.playerId == you.id && entry.predicted == entry.won,
          ),
        )
        .length;
    final theme = Theme.of(context).textTheme;
    final title = winners.length > 1
        ? _t('tie').replaceAll(
            '{players}',
            "${winnerNames.take(winnerNames.length - 1).join(', ')} ${_t('and')} ${winnerNames.last}",
          )
        : winners.single is HumanPlayer
        ? _t('you_win')
        : _t('winner').replaceAll('{player}', winners.single.name);

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.auto_awesome,
                  color: ArcanaTheme.gold,
                  size: 31,
                ),
                const SizedBox(height: 10),
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.headlineMedium,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _t('your_placement')
                      .replaceAll('{place}', '${_rank(ranked, you)}')
                      .replaceAll('{total}', '${ranked.length}'),
                  textAlign: TextAlign.center,
                  style: theme.bodyLarge?.copyWith(color: ArcanaTheme.mist),
                ),
                Text(
                  _t('stats_exact')
                      .replaceAll('{exact}', '$exact')
                      .replaceAll('{total}', '${rounds.length}'),
                  textAlign: TextAlign.center,
                  style: theme.bodyMedium?.copyWith(color: ArcanaTheme.mist),
                ),
                const SizedBox(height: 22),
                StandingsList(loc: loc, players: ranked),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: onPlayAgain,
                  icon: const Icon(Icons.replay_rounded),
                  label: Text(_t('play_again')),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    TextButton(
                      onPressed: onHistory,
                      child: Text(_t('round_history')),
                    ),
                    TextButton(onPressed: onLobby, child: Text(_t('home'))),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class StandingsList extends StatelessWidget {
  const StandingsList({super.key, required this.loc, required this.players});

  final LocalizationService loc;
  final List<Player> players;

  @override
  Widget build(BuildContext context) {
    final ranked = [...players]..sort((a, b) => b.score.compareTo(a.score));
    final heading = Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(color: ArcanaTheme.mist);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ArcanaTheme.surface,
        border: Border.all(color: ArcanaTheme.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(arcanaCopy(loc, 'player'), style: heading),
                  ),
                  Text(arcanaCopy(loc, 'points'), style: heading),
                ],
              ),
            ),
            for (final player in ranked)
              StandingRow(
                rank: _rank(ranked, player),
                name: arcanaPlayerName(player, loc),
                score: player.score,
                emphasis: player is HumanPlayer,
              ),
          ],
        ),
      ),
    );
  }
}

int _rank(List<Player> ranked, Player player) {
  return ranked.indexWhere((candidate) => candidate.score == player.score) + 1;
}
