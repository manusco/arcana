import 'package:flutter_test/flutter_test.dart';
import 'package:arcana/models/card.dart';
import 'package:arcana/models/enums.dart';
import 'package:arcana/models/player.dart';
import 'package:arcana/models/game_state.dart';
import 'package:arcana/services/ai_service.dart';

void main() {
  late AiService aiService;
  late GameState gameState;

  setUp(() {
    aiService = AiService();
    gameState = GameState();
  });

  group('AI Bidding Strategy', () {
    test('Wizards should bid 1 each', () {
      final player = BotPlayer(id: '1', name: 'AI');
      player.hand.add(
        Card(
          type: CardType.ARCANUM,
          color: CardColor.NONE,
          id: 'w1',
          imageAssetPath: '',
        ),
      );
      player.hand.add(
        Card(
          type: CardType.ARCANUM,
          color: CardColor.NONE,
          id: 'w2',
          imageAssetPath: '',
        ),
      );

      final bid = aiService.calculateBid(player, gameState);
      expect(bid, 2);
    });

    test('Shadows should bid 0', () {
      final player = BotPlayer(id: '1', name: 'AI');
      player.hand.add(
        Card(
          type: CardType.SHADOW,
          color: CardColor.NONE,
          id: 's1',
          imageAssetPath: '',
        ),
      );
      player.hand.add(
        Card(
          type: CardType.SHADOW,
          color: CardColor.NONE,
          id: 's2',
          imageAssetPath: '',
        ),
      );

      final bid = aiService.calculateBid(player, gameState);
      expect(bid, 0);
    });

    test('High trumps should likely bid 1', () {
      final player = BotPlayer(id: '1', name: 'AI');
      gameState.trumpColor = CardColor.BLOOD;
      player.hand.add(
        Card(
          type: CardType.NUMBER,
          color: CardColor.BLOOD,
          value: 13,
          id: 't13',
          imageAssetPath: '',
        ),
      );

      final bid = aiService.calculateBid(player, gameState);
      expect(bid, 1);
    });
  });

  group('AI Playing Strategy', () {
    test(
      'a different hidden hand keeps the same public-information decision',
      () {
        final human = HumanPlayer(id: 'h', name: 'Human');
        final bot = BotPlayer(id: 'b', name: 'Bot', skillLevel: 3)
          ..predictedTricks = 1;
        final cards = [
          Card(
            type: CardType.NUMBER,
            color: CardColor.BLOOD,
            value: 3,
            id: 'b3',
            imageAssetPath: '',
          ),
          Card(
            type: CardType.NUMBER,
            color: CardColor.SPIRIT,
            value: 13,
            id: 's13',
            imageAssetPath: '',
          ),
          Card(
            type: CardType.ARCANUM,
            color: CardColor.NONE,
            id: 'arc',
            imageAssetPath: '',
          ),
          Card(
            type: CardType.NUMBER,
            color: CardColor.BLOOD,
            value: 13,
            id: 'b13',
            imageAssetPath: '',
          ),
        ];
        bot.hand.addAll(cards.take(2));
        human.hand.add(cards[2]);
        gameState
          ..players = [human, bot]
          ..trumpColor = CardColor.BLOOD
          ..currentPlayerIndex = 1
          ..deck = [cards[3]];

        final bid = aiService.calculateBid(bot, gameState);
        final move = aiService.chooseCardToPlay(bot, gameState);
        human.hand[0] = cards[3];
        gameState.deck[0] = cards[2];

        expect(aiService.calculateBid(bot, gameState), bid);
        expect(aiService.chooseCardToPlay(bot, gameState), same(move));
      },
    );

    test('Should try to win with highest non-wizard when leading', () {
      final player = BotPlayer(id: '1', name: 'AI');
      player.predictedTricks = 1;
      player.wonTricks = 0;

      final low = Card(
        type: CardType.NUMBER,
        color: CardColor.BLOOD,
        value: 2,
        id: 'low',
        imageAssetPath: '',
      );
      final high = Card(
        type: CardType.NUMBER,
        color: CardColor.BLOOD,
        value: 12,
        id: 'high',
        imageAssetPath: '',
      );

      player.hand.addAll([low, high]);

      final chosen = aiService.chooseCardToPlay(player, gameState);
      expect(chosen.id, 'high');
    });

    test('Should try to lose with lowest when leading and target met', () {
      final player = BotPlayer(id: '1', name: 'AI');
      player.predictedTricks = 1;
      player.wonTricks = 1;

      final low = Card(
        type: CardType.NUMBER,
        color: CardColor.BLOOD,
        value: 2,
        id: 'low',
        imageAssetPath: '',
      );
      final high = Card(
        type: CardType.NUMBER,
        color: CardColor.BLOOD,
        value: 12,
        id: 'high',
        imageAssetPath: '',
      );

      player.hand.addAll([low, high]);

      final chosen = aiService.chooseCardToPlay(player, gameState);
      expect(chosen.id, 'low');
    });

    test('saves an Arcanum when an earlier Arcanum has already won', () {
      final human = HumanPlayer(id: 'h', name: 'Human');
      final bot = BotPlayer(id: 'b', name: 'Bot')..predictedTricks = 1;
      final first = Card(
        type: CardType.ARCANUM,
        color: CardColor.NONE,
        id: 'a1',
        imageAssetPath: '',
      );
      final second = Card(
        type: CardType.ARCANUM,
        color: CardColor.NONE,
        id: 'a2',
        imageAssetPath: '',
      );
      final low = Card(
        type: CardType.NUMBER,
        color: CardColor.BLOOD,
        value: 2,
        id: 'low',
        imageAssetPath: '',
      );
      bot.hand.addAll([second, low]);
      gameState.players = [human, bot];
      gameState.currentPlayerIndex = 1;
      gameState.currentTrick.add(PlayedCard(card: first, playerId: human.id));

      expect(aiService.chooseCardToPlay(bot, gameState), same(low));
    });
  });
}
