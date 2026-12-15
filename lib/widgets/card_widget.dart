import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/card.dart' as game;
import '../models/enums.dart';
import '../services/localization_service.dart';
import 'table_copy.dart';

extension CardSuitStyle on CardColor {
  Color get ink => switch (this) {
    CardColor.BLOOD => const Color(0xFF8C263E),
    CardColor.SPIRIT => const Color(0xFF244990),
    CardColor.NATURE => const Color(0xFF285A44),
    CardColor.LIGHT => const Color(0xFF76500C),
    CardColor.NONE => const Color(0xFF504960),
  };

  Color get glow => switch (this) {
    CardColor.BLOOD => const Color(0xFFF091A4),
    CardColor.SPIRIT => const Color(0xFFA6C0FF),
    CardColor.NATURE => const Color(0xFF90D6AC),
    CardColor.LIGHT => const Color(0xFFF6D17E),
    CardColor.NONE => const Color(0xFFC9B7EA),
  };

  String localized(LocalizationService loc) =>
      loc.translate('suit_${name.toLowerCase()}');
}

String cardLabel(
  game.Card card,
  LocalizationService loc,
) => switch (card.type) {
  CardType.ARCANUM => loc.translate('a11y_card_arcanum'),
  CardType.SHADOW => loc.translate('a11y_card_shadow'),
  CardType.NUMBER =>
    "${card.value} ${loc.translate('card_of')} ${card.color.localized(loc)}",
};

class SuitPip extends StatelessWidget {
  const SuitPip({
    super.key,
    required this.suit,
    required this.color,
    required this.size,
  });

  final CardColor suit;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _SuitPipPainter(suit, color),
  );
}

class _SuitPipPainter extends CustomPainter {
  const _SuitPipPainter(this.suit, this.color);

  final CardColor suit;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = switch (suit) {
      CardColor.BLOOD =>
        Path()
          ..moveTo(12, 21)
          ..cubicTo(9, 18, 2, 13.5, 2, 8)
          ..cubicTo(2, 3.5, 8.5, 1, 12, 6)
          ..cubicTo(15.5, 1, 22, 3.5, 22, 8)
          ..cubicTo(22, 13.5, 15, 18, 12, 21)
          ..close(),
      CardColor.SPIRIT =>
        Path()
          ..moveTo(12, 2)
          ..cubicTo(15, 5, 22, 9.5, 22, 14)
          ..cubicTo(22, 18.5, 16, 20, 13.5, 16)
          ..quadraticBezierTo(13.5, 21, 17, 22)
          ..lineTo(7, 22)
          ..quadraticBezierTo(10.5, 21, 10.5, 16)
          ..cubicTo(8, 20, 2, 18.5, 2, 14)
          ..cubicTo(2, 9.5, 9, 5, 12, 2)
          ..close(),
      CardColor.NATURE =>
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(12, 6.7), radius: 4.7))
          ..addOval(Rect.fromCircle(center: const Offset(7, 13), radius: 4.9))
          ..addOval(Rect.fromCircle(center: const Offset(17, 13), radius: 4.9))
          ..moveTo(12, 11)
          ..quadraticBezierTo(13, 20, 17, 22)
          ..lineTo(7, 22)
          ..quadraticBezierTo(11, 20, 12, 11)
          ..close(),
      CardColor.LIGHT =>
        Path()
          ..moveTo(12, 1)
          ..lineTo(21, 12)
          ..lineTo(12, 23)
          ..lineTo(3, 12)
          ..close(),
      CardColor.NONE => Path(),
    };
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(outline, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SuitPipPainter oldDelegate) =>
      oldDelegate.suit != suit || oldDelegate.color != color;
}

class CardWidget extends StatelessWidget {
  final game.Card card;
  final VoidCallback? onTap;
  final bool isSelected;
  final bool unavailable;
  final double width;
  final double height;

  const CardWidget({
    super.key,
    required this.card,
    this.onTap,
    this.isSelected = false,
    this.unavailable = false,
    this.width = 80,
    this.height = 120,
  });

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocalizationService>();
    final face = cardLabel(card, loc);
    final ink = switch (card.type) {
      CardType.ARCANUM => const Color(0xFF562A78),
      CardType.SHADOW => const Color(0xFF41394E),
      CardType.NUMBER => card.color.ink,
    };
    final rank = switch (card.type) {
      CardType.ARCANUM => 'A',
      CardType.SHADOW => 'S',
      CardType.NUMBER => '${card.value}',
    };
    final scale = width / 80;
    final radius = BorderRadius.circular(9 * scale);
    final paper = card.type == CardType.SHADOW
        ? const Color(0xFFDCD4DC)
        : const Color(0xFFF6E9CE);
    final playingLabel = loc.table('play_card', {'card': face});

    return Semantics(
      label: unavailable ? loc.table('unavailable_card', {'card': face}) : face,
      button: onTap != null,
      hint: onTap != null ? playingLabel : null,
      onTap: onTap,
      excludeSemantics: true,
      child: MediaQuery.withNoTextScaling(
        child: Opacity(
          opacity: unavailable ? 0.55 : 1,
          child: Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.42),
                  blurRadius: 9 * scale,
                  offset: Offset(0, 5 * scale),
                ),
                if (isSelected)
                  const BoxShadow(color: Color(0x70F4CA78), blurRadius: 14),
              ],
            ),
            child: Material(
              clipBehavior: Clip.antiAlias,
              borderRadius: radius,
              color: paper,
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      paper,
                      Color.alphaBlend(ink.withValues(alpha: .13), paper),
                    ],
                  ),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFFF0C47A)
                        : ink.withValues(alpha: .67),
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: InkWell(
                  borderRadius: radius,
                  onTap: onTap,
                  excludeFromSemantics: true,
                  mouseCursor: onTap != null
                      ? SystemMouseCursors.click
                      : MouseCursor.defer,
                  focusColor: const Color(0x8EFFAB35),
                  hoverColor: const Color(0x30F6BC62),
                  highlightColor: const Color(0x55B26A18),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _CardEngraving(
                        ink: ink,
                        special: card.type != CardType.NUMBER,
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            top: 5 * scale,
                            left: 7 * scale,
                            child: _CardIndex(
                              rank: rank,
                              suit: card.type == CardType.NUMBER
                                  ? card.color
                                  : null,
                              ink: ink,
                              scale: scale,
                            ),
                          ),
                          Positioned(
                            bottom: 5 * scale,
                            right: 7 * scale,
                            child: Transform.rotate(
                              angle: math.pi,
                              child: _CardIndex(
                                rank: rank,
                                suit: card.type == CardType.NUMBER
                                    ? card.color
                                    : null,
                                ink: ink,
                                scale: scale,
                              ),
                            ),
                          ),
                          Center(
                            child: card.type == CardType.NUMBER
                                ? SuitPip(
                                    suit: card.color,
                                    size: 33 * scale,
                                    color: ink,
                                  )
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        card.type == CardType.ARCANUM
                                            ? Icons.auto_fix_high
                                            : Icons.theater_comedy,
                                        size: 33 * scale,
                                        color: ink,
                                      ),
                                      if (width >= 62)
                                        Text(
                                          loc.translate(
                                            card.type == CardType.ARCANUM
                                                ? 'card_arcanum_label'
                                                : 'card_shadow_label',
                                          ),
                                          style: TextStyle(
                                            color: ink,
                                            fontSize: 8.5 * scale,
                                            letterSpacing: .5 * scale,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardIndex extends StatelessWidget {
  const _CardIndex({
    required this.rank,
    required this.suit,
    required this.ink,
    required this.scale,
  });

  final String rank;
  final CardColor? suit;
  final Color ink;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          rank,
          style: TextStyle(
            color: ink,
            height: .98,
            fontSize: 20 * scale,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (suit case final color?)
          SuitPip(suit: color, color: ink, size: 13 * scale),
      ],
    );
  }
}

class _CardEngraving extends CustomPainter {
  const _CardEngraving({required this.ink, required this.special});

  final Color ink;
  final bool special;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final width = size.width;
    final line = Paint()
      ..color = ink.withValues(alpha: .24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .75;
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: width * .59,
        height: size.height * .69,
      ),
      line,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: width * .50,
        height: size.height * .58,
      ),
      line,
    );
    final rays = special ? 12 : 8;
    for (var index = 0; index < rays; index++) {
      final angle = 2 * math.pi * index / rays;
      final ray = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + ray * width * .30,
        center + ray * width * .35,
        line,
      );
    }
    final inset = Rect.fromLTWH(3, 3, size.width - 6, size.height - 6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(inset, Radius.circular(width * .066)),
      line,
    );
  }

  @override
  bool shouldRepaint(_CardEngraving oldDelegate) =>
      oldDelegate.ink != ink || oldDelegate.special != special;
}
