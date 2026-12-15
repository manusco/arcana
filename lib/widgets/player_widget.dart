import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/player.dart';
import '../services/localization_service.dart';
import '../theme/arcana_theme.dart';
import 'table_copy.dart';

class PlayerWidget extends StatelessWidget {
  final Player player;
  final bool isCurrentPlayer;
  final bool isDealer;
  final bool compact;

  const PlayerWidget({
    super.key,
    required this.player,
    this.isCurrentPlayer = false,
    this.isDealer = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocalizationService>();
    final textStyle = Theme.of(context).textTheme;
    final badge = isCurrentPlayer
        ? Icons.circle
        : isDealer
        ? Icons.style_outlined
        : null;
    final details = [
      player.name,
      if (isDealer) loc.translate('dealer'),
      if (isCurrentPlayer) loc.table('acting'),
      player.hasBid
          ? loc.table('seat_bid', {
              'won': player.wonTricks,
              'bid': player.predictedTricks,
            })
          : loc.table('pending_bid'),
      loc.table('seat_score', {'score': player.score}),
    ].join('. ');
    return Tooltip(
      message: details,
      excludeFromSemantics: true,
      child: Semantics(
        label: details,
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 125),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 4 : 10,
            vertical: compact ? 6 : 8,
          ),
          decoration: BoxDecoration(
            color: isCurrentPlayer
                ? const Color(0xFF2D2337)
                : ArcanaTheme.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isCurrentPlayer ? ArcanaTheme.gold : ArcanaTheme.line,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (badge != null) ...[
                    Icon(
                      badge,
                      size: isCurrentPlayer ? 6 : 11,
                      color: ArcanaTheme.gold,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      player.name,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: textStyle.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isCurrentPlayer
                            ? ArcanaTheme.gold
                            : ArcanaTheme.parchment,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                player.hasBid
                    ? '${player.wonTricks} / ${player.predictedTricks}'
                    : '·',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textStyle.titleSmall?.copyWith(
                  color: player.hasBid
                      ? ArcanaTheme.parchment
                      : ArcanaTheme.mist,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
