import 'package:flutter/material.dart';

import '../models/enums.dart';
import '../models/game_state.dart';
import '../models/player.dart';
import '../services/high_score_service.dart';
import '../services/localization_service.dart';
import '../theme/arcana_theme.dart';
import '../viewmodels/game_viewmodel.dart';
import 'arcana_copy.dart';

typedef MatchSetup = ({
  int players,
  String? name,
  MatchLength length,
  bool fast,
});

Future<T?> showArcanaDialog<T>(
  BuildContext context,
  LocalizationService loc,
  String title,
  WidgetBuilder builder,
) {
  final close = arcanaCopy(loc, 'close');
  return showDialog<T>(
    context: context,
    barrierLabel: close,
    animationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (context) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: close,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 8),
              Flexible(child: SingleChildScrollView(child: builder(context))),
            ],
          ),
        ),
      ),
    ),
  );
}

class MatchSetupForm extends StatefulWidget {
  const MatchSetupForm({
    super.key,
    required this.loc,
    required this.initial,
    required this.replacing,
  });

  final LocalizationService loc;
  final MatchSetup initial;
  final bool replacing;

  @override
  State<MatchSetupForm> createState() => _MatchSetupFormState();
}

class _MatchSetupFormState extends State<MatchSetupForm> {
  late int _players = widget.initial.players;
  late MatchLength _length = widget.initial.length;
  late bool _fast = widget.initial.fast;
  late final _name = TextEditingController(text: widget.initial.name);

  String _t(String key) => arcanaCopy(widget.loc, key);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (widget.replacing) {
      final confirmed = await showDialog<bool>(
        context: context,
        barrierLabel: _t('cancel'),
        animationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : null,
        builder: (context) => AlertDialog(
          title: Text(_t('replace_title')),
          content: Text(_t('replace_copy')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(_t('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(_t('new_match')),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    final name = _name.text.trim();
    Navigator.pop<MatchSetup>(context, (
      players: _players,
      name: name.isEmpty ? null : name,
      length: _length,
      fast: _fast,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final title = Theme.of(context).textTheme.titleMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_t('length'), style: title),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final length in MatchLength.values)
              ChoiceChip(
                label: Text(
                  _t(length.name),
                  style: TextStyle(
                    color: length == _length
                        ? ArcanaTheme.gold
                        : ArcanaTheme.parchment,
                  ),
                ),
                selected: length == _length,
                onSelected: (_) => setState(() => _length = length),
              ),
          ],
        ),
        Text(
          _length == MatchLength.quick
              ? _t('five_rounds')
              : _t('full_rounds').replaceAll(
                  '{rounds}',
                  GameViewModel.roundsFor(_players, _length).toString(),
                ),
          style: const TextStyle(color: ArcanaTheme.mist),
        ),
        const SizedBox(height: 20),
        Text(_t('table_size'), style: title),
        const SizedBox(height: 5),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (var count = 2; count <= 6; count++)
              ChoiceChip(
                label: Text(
                  '$count',
                  style: TextStyle(
                    color: _players == count
                        ? ArcanaTheme.gold
                        : ArcanaTheme.parchment,
                  ),
                ),
                selected: _players == count,
                showCheckmark: false,
                onSelected: (_) => setState(() => _players = count),
              ),
          ],
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _name,
          maxLength: 24,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: _t('optional_name'),
            helperText: _t('name_hint'),
            helperMaxLines: 3,
          ),
        ),
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(_t('fast_pace')),
          subtitle: Text(_t('fast_pace_hint')),
          value: _fast,
          onChanged: (value) => setState(() => _fast = value),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _start,
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(_t('play')),
        ),
      ],
    );
  }
}

class RulesReference extends StatelessWidget {
  const RulesReference({super.key, required this.loc});

  final LocalizationService loc;
  String _t(String key) => arcanaCopy(loc, key);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_t('goal'), style: Theme.of(context).textTheme.bodyLarge),
        _rule(context, Icons.layers_outlined, 'deal_header', ['deal']),
        _rule(context, Icons.visibility_outlined, 'bid_header', ['bid']),
        _rule(context, Icons.style_outlined, 'trick_header', [
          'trick',
          'leader',
        ]),
        _rule(context, Icons.calculate_outlined, 'scoring_title', [
          'score_correct_text',
          'exact_example',
          'score_failed_text',
          'miss_example',
        ]),
      ],
    );
  }

  Widget _rule(
    BuildContext context,
    IconData icon,
    String title,
    List<String> paragraphs,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 19),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: ArcanaTheme.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    _t(title),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
            ],
          ),
          for (final key in paragraphs)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Text(
                _t(key),
                style: const TextStyle(color: ArcanaTheme.mist),
              ),
            ),
        ],
      ),
    );
  }
}

class ClassicRecords extends StatefulWidget {
  const ClassicRecords({super.key, required this.loc});

  final LocalizationService loc;

  @override
  State<ClassicRecords> createState() => _ClassicRecordsState();
}

class _ClassicRecordsState extends State<ClassicRecords> {
  late final _lookup = HighScoreService().getHighScores();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<HighScoreEntry>>(
      future: _lookup,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text(arcanaCopy(widget.loc, 'load_failed'));
        }
        if (!snapshot.hasData) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final scores = snapshot.data!;
        if (scores.isEmpty) {
          return Text(arcanaCopy(widget.loc, 'records_empty'));
        }
        return Column(
          children: [
            for (var index = 0; index < scores.length; index++)
              StandingRow(
                rank: index + 1,
                name: scores[index].username,
                score: scores[index].score,
              ),
          ],
        );
      },
    );
  }
}

class RoundHistory extends StatelessWidget {
  const RoundHistory({super.key, required this.loc, required this.rounds});

  final LocalizationService loc;
  final List<RoundResult> rounds;

  String _t(String key) => arcanaCopy(loc, key);

  @override
  Widget build(BuildContext context) {
    if (rounds.isEmpty) return Text(_t('history_empty'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final round in rounds.reversed) _historyTile(round)],
    );
  }

  Widget _historyTile(RoundResult round) {
    final title = _t('round_number').replaceAll('{round}', '${round.round}');
    return ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(horizontal: 6),
      title: Text(title),
      initiallyExpanded: identical(round, rounds.last),
      children: [
        for (final entry in round.scores)
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            title: Text(
              entry.playerId == 'p1' && entry.playerName == 'You'
                  ? _t('you')
                  : entry.playerName,
            ),
            subtitle: Text(
              _t('round_summary')
                  .replaceAll('{predicted}', '${entry.predicted}')
                  .replaceAll('{won}', '${entry.won}')
                  .replaceAll('{delta}', _signed(entry.delta)),
            ),
            trailing: Text('${entry.total}'),
          ),
      ],
    );
  }
}

class StandingRow extends StatelessWidget {
  const StandingRow({
    super.key,
    required this.rank,
    required this.name,
    required this.score,
    this.emphasis = false,
  });

  final int rank;
  final String name;
  final int score;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      horizontalTitleGap: 10,
      tileColor: emphasis ? ArcanaTheme.raised : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      leading: Text('$rank', style: const TextStyle(color: ArcanaTheme.gold)),
      title: Text(name),
      trailing: Text('$score', style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

String arcanaPlayerName(Player player, LocalizationService loc) {
  if (player is! HumanPlayer) return player.name;
  final label = player.name.trim();
  return label.isEmpty || label == 'You'
      ? arcanaCopy(loc, 'you')
      : '$label ${arcanaCopy(loc, 'you_suffix')}';
}

String _signed(int value) => value > 0 ? '+$value' : '$value';
