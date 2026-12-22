import 'package:flutter/material.dart';

import '../services/localization_service.dart';
import '../theme/arcana_theme.dart';
import 'arcana_copy.dart';

class ArcanaLobby extends StatelessWidget {
  const ArcanaLobby({
    super.key,
    required this.loc,
    required this.canResume,
    required this.resuming,
    required this.onResume,
    required this.onNewMatch,
    required this.onRules,
    required this.onRecords,
    this.onTransfer,
  });

  final LocalizationService loc;
  final bool canResume;
  final bool resuming;
  final VoidCallback onResume;
  final VoidCallback onNewMatch;
  final VoidCallback onRules;
  final VoidCallback onRecords;
  final VoidCallback? onTransfer;

  String _t(String key) => arcanaCopy(loc, key);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 820;
          final inset = wide ? 32.0 : 16.0;
          final actions = _actions(context, wide);
          final picture = _LobbyArt(height: wide ? 558 : 226);
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1340),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(inset, 12, inset, inset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Icon(Icons.auto_awesome, color: ArcanaTheme.gold),
                        PopupMenuButton<String>(
                          tooltip: _t('language'),
                          initialValue: loc.currentLocale.languageCode,
                          onSelected: loc.changeLocale,
                          position: PopupMenuPosition.under,
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'en', child: Text('English')),
                            PopupMenuItem(value: 'de', child: Text('Deutsch')),
                          ],
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 13,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.language, size: 19),
                                const SizedBox(width: 8),
                                Text(
                                  loc.currentLocale.languageCode == 'de'
                                      ? 'Deutsch'
                                      : 'English',
                                ),
                                const Icon(Icons.expand_more, size: 18),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(flex: 7, child: picture),
                          const SizedBox(width: 46),
                          Expanded(flex: 5, child: actions),
                        ],
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          picture,
                          const SizedBox(height: 22),
                          actions,
                        ],
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _actions(BuildContext context, bool wide) {
    final theme = Theme.of(context).textTheme;
    final child = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Arcana',
            style: (wide ? theme.displayLarge : theme.displaySmall)?.copyWith(
              color: ArcanaTheme.parchment,
              fontSize: wide ? 75 : 52,
              height: 1.07,
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          _t('subtitle'),
          style: theme.titleMedium?.copyWith(color: ArcanaTheme.gold),
        ),
        const SizedBox(height: 17),
        Text(
          _t('pitch'),
          style: theme.bodyLarge?.copyWith(color: ArcanaTheme.mist),
        ),
        const SizedBox(height: 28),
        if (canResume) ...[
          FilledButton.icon(
            onPressed: resuming ? null : onResume,
            icon: resuming
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow_rounded),
            label: Text(_t('return_to_table')),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: resuming ? null : onNewMatch,
            child: Text(_t('new_match')),
          ),
        ] else
          FilledButton.icon(
            onPressed: onNewMatch,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(_t('new_match')),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              onPressed: onRules,
              icon: const Icon(Icons.menu_book_outlined, size: 20),
              label: Text(_t('how_to_play')),
            ),
            TextButton.icon(
              onPressed: onRecords,
              icon: const Icon(Icons.leaderboard_outlined, size: 20),
              label: Text(_t('records')),
            ),
            if (onTransfer != null)
              TextButton.icon(
                onPressed: resuming ? null : onTransfer,
                icon: const Icon(Icons.swap_horiz, size: 20),
                label: Text(_t('player_data')),
              ),
          ],
        ),
      ],
    );

    return wide
        ? Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 22),
                child: child,
              ),
            ),
          )
        : child;
  }
}

class _LobbyArt extends StatelessWidget {
  const _LobbyArt({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: ArcanaTheme.raised),
            Image.asset(
              'assets/images/arcana_lobby.jpg',
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.15),
              excludeFromSemantics: true,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0x660C0914)],
                  stops: [0.7, 1],
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: ArcanaTheme.line),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
