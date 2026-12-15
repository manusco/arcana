import 'dart:async';
import 'package:flutter/foundation.dart';

import '../models/card.dart';
import '../models/enums.dart';
import '../models/game_state.dart';
import '../models/player.dart';
import '../services/ai_service.dart';
import '../services/game_service.dart';
import '../services/high_score_service.dart';
import '../services/localization_service.dart';
import '../services/match_storage.dart';

class GameViewModel extends ChangeNotifier {
  GameViewModel({GameService? gameService, AiService? aiService})
    : _gameService = gameService ?? GameService(),
      _aiService = aiService ?? AiService();

  GameService _gameService;
  final AiService _aiService;
  final MatchStorage _storage = MatchStorage();
  LocalizationService? _localizationService;
  Timer? _timer;
  bool _disposed = false;
  bool _tableActive = true;
  int _revision = 0;

  GamePhase _phase = GamePhase.SETUP;
  GamePhase get phase => _phase;
  GameState get gameState => _gameService.gameState;

  String? _statusKey;
  Map<String, String> _statusParams = const {};
  String? get statusMessage {
    final key = _statusKey;
    if (key == null) return null;
    var message = _localizationService?.translate(key) ?? key;
    for (final entry in _statusParams.entries) {
      message = message.replaceAll('{${entry.key}}', entry.value);
    }
    return message;
  }

  String? _username;
  String? get username => _username;

  MatchLength _matchLength = MatchLength.classic;
  MatchLength get matchLength => _matchLength;
  int get totalRounds => gameState.players.isEmpty
      ? 0
      : roundsFor(gameState.players.length, _matchLength);

  static int roundsFor(int playerCount, MatchLength length) =>
      GameService.roundsFor(playerCount, length);

  bool _fastPace = false;
  bool get fastPace => _fastPace;
  void setFastPace(bool fast) {
    if (_fastPace == fast) return;
    _fastPace = fast;
    if (fast && _timer != null) {
      _resumeTurn();
    } else {
      _publish();
    }
  }

  void setTableActive(bool active) {
    if (_tableActive == active) return;
    _tableActive = active;
    if (!_tableActive) {
      _cancelPending();
    } else if (_inProgress) {
      _resumeTurn();
    }
  }

  bool get _inProgress =>
      gameState.players.isNotEmpty && _phase != GamePhase.GAME_OVER;
  bool get _isHumanTurn =>
      gameState.players.isNotEmpty && gameState.currentPlayer is HumanPlayer;

  List<int> get bidOptions => _phase == GamePhase.BIDDING && _isHumanTurn
      ? _gameService.legalBids()
      : const [];
  int get tricksRemaining => gameState.round - gameState.completedTricks.length;
  PlayedCard? get provisionalWinner => GameService.winningCard(gameState);
  CardColor? get requiredFollowSuit => _phase == GamePhase.PLAYING
      ? GameService.requiredFollowSuit(gameState, gameState.currentPlayer)
      : null;
  TrickResolution? get trickResolution => _phase == GamePhase.TRICK_RESOLVING
      ? GameService.describeTrick(gameState)
      : null;
  TrickResolution? get lastTrick => gameState.completedTricks.lastOrNull;
  List<RoundResult> get matchResults =>
      List.unmodifiable(gameState.matchResults);
  List<RoundPlayerResult> get roundResults =>
      gameState.matchResults.lastOrNull?.scores ?? const [];

  void setLocalizationService(LocalizationService service) =>
      _localizationService = service;

  void startGame(
    int playerCount, [
    String? username,
    MatchLength length = MatchLength.classic,
  ]) {
    if (playerCount < 2 || playerCount > 6) return;
    _cancelPending();
    _tableActive = true;
    _username = username?.trim();
    _matchLength = length;
    const bots = [
      ('Mio', 0.0, 3),
      ('Nea', 0.18, 3),
      ('Nero', 0.50, 2),
      ('Aura', -0.30, 2),
      ('Varius', 0.0, 1),
    ];
    _gameService.initGame([
      HumanPlayer(
        id: 'p1',
        name: (_username?.isNotEmpty ?? false) ? _username! : 'You',
      ),
      for (var index = 0; index < playerCount - 1; index++)
        BotPlayer(
          id: 'b${index + 1}',
          name: bots[index].$1,
          riskFactor: bots[index].$2,
          skillLevel: bots[index].$3,
        ),
    ]);
    _gameService.startRound();
    _beginRound();
  }

  void restartGame(int playerCount, [String? username, MatchLength? length]) =>
      startGame(playerCount, username, length ?? _matchLength);

  Future<bool> hasSavedMatch() async =>
      _inProgress || await _storage.read() != null;

  Future<bool> resumeMatch() async {
    if (_inProgress) {
      setTableActive(true);
      return true;
    }
    final revision = _revision;
    final saved = await _storage.read();
    if (_disposed || revision != _revision || saved == null) return false;
    _cancelPending();
    _tableActive = true;
    _gameService = GameService(restoredState: saved.gameState);
    _matchLength = saved.length;
    _username = saved.username;
    _fastPace = saved.fastPace;
    _phase = saved.phase;
    if (_phase == GamePhase.SETUP) {
      _beginRound();
    } else {
      _resumeTurn();
    }
    return true;
  }

  void _beginRound() {
    _phase = GamePhase.SETUP;
    if (gameState.trumpColor != null) {
      _advanceToBidding();
      return;
    }
    final dealer = gameState.players[gameState.dealerIndex];
    if (dealer is BotPlayer) {
      gameState.trumpColor = _aiService.chooseTrump(dealer);
      _advanceToBidding();
      return;
    }
    _setStatus('choose_trump_color');
    _publish();
  }

  void setTrumpColor(CardColor color) {
    if (!_tableActive ||
        _phase != GamePhase.SETUP ||
        gameState.players.isEmpty ||
        gameState.trumpCard?.type != CardType.ARCANUM ||
        gameState.trumpColor != null ||
        color == CardColor.NONE ||
        gameState.players[gameState.dealerIndex] is! HumanPlayer) {
      return;
    }
    gameState.trumpColor = color;
    _advanceToBidding();
  }

  void _advanceToBidding() {
    _phase = GamePhase.BIDDING;
    _resumeTurn();
  }

  void _resumeTurn() {
    switch (_phase) {
      case GamePhase.BIDDING:
        _setStatus(_isHumanTurn ? 'your_turn_to_bid' : 'bidding_phase');
        if (!_isHumanTurn) _schedule(_botBid, normal: 260, fast: 90);
      case GamePhase.PLAYING:
        _setStatus(_isHumanTurn ? 'your_turn_to_play' : 'play_phase_started');
        if (!_isHumanTurn) _schedule(_botPlay, normal: 300, fast: 110);
      case GamePhase.TRICK_RESOLVING:
        final winnerId = GameService.describeTrick(gameState).winnerId;
        final winner = gameState.players.firstWhere(
          (player) => player.id == winnerId,
        );
        _setStatus('player_won_trick', {'player': winner.name});
        _schedule(_resolveTrick, normal: 650, fast: 260);
      case GamePhase.ROUND_OVER:
        _setStatus('round_over');
      default:
        return;
    }
    _publish();
  }

  void submitBid(int bid) {
    if (_tableActive && _phase == GamePhase.BIDDING && _isHumanTurn) {
      _submitBid(bid);
    }
  }

  void _botBid() {
    final player = gameState.currentPlayer;
    final legal = _gameService.legalBids();
    _submitBid(_aiService.calculateBid(player, gameState, legalBids: legal));
  }

  void _submitBid(int bid) {
    if (!_gameService.submitBid(bid)) return;
    if (gameState.players.every((player) => player.hasBid)) {
      _phase = GamePhase.PLAYING;
    }
    _resumeTurn();
  }

  bool canHumanPlay(Card card) =>
      _tableActive &&
      _phase == GamePhase.PLAYING &&
      _isHumanTurn &&
      _gameService.isValidMove(gameState.currentPlayer, card);

  void playCard(Card card) {
    if (canHumanPlay(card)) _playCard(card);
  }

  void _botPlay() => _playCard(
    _aiService.chooseCardToPlay(gameState.currentPlayer, gameState),
  );

  void _playCard(Card card) {
    _gameService.playCard(gameState.currentPlayer, card);
    if (gameState.currentTrick.length == gameState.players.length) {
      _phase = GamePhase.TRICK_RESOLVING;
    }
    _resumeTurn();
  }

  void _resolveTrick() {
    _gameService.finishTrick();
    _phase = GamePhase.PLAYING;
    if (gameState.completedTricks.length == gameState.round) {
      _gameService.finishRound();
      _phase = GamePhase.ROUND_OVER;
    }
    _resumeTurn();
  }

  void continueRound() {
    if (!_tableActive || _phase != GamePhase.ROUND_OVER) return;
    if (gameState.round < totalRounds) {
      _gameService.nextRound();
      _beginRound();
      return;
    }
    _phase = GamePhase.GAME_OVER;
    _setStatus('game_over');
    unawaited(_recordClassicScore());
    _publish();
  }

  Future<void> _recordClassicScore() async {
    final name = _username;
    if (_matchLength != MatchLength.classic || name == null || name.isEmpty) {
      return;
    }
    try {
      await HighScoreService().saveHighScore(
        name,
        gameState.players.first.score,
      );
    } catch (error) {
      debugPrint('Could not save Arcana score: $error');
    }
  }

  void _setStatus(String key, [Map<String, String> params = const {}]) {
    _statusKey = key;
    _statusParams = params;
  }

  void _publish() {
    if (_disposed) return;
    if (_inProgress) {
      _storage.save(
        MatchSnapshot(
          gameState: gameState,
          phase: _phase,
          length: _matchLength,
          username: _username,
          fastPace: _fastPace,
        ),
      );
    } else if (_phase == GamePhase.GAME_OVER) {
      _storage.clear();
    }
    notifyListeners();
  }

  void _schedule(
    VoidCallback action, {
    required int normal,
    required int fast,
  }) {
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: _fastPace ? fast : normal), () {
      _timer = null;
      if (!_disposed && _tableActive) action();
    });
  }

  void _cancelPending() {
    _revision++;
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelPending();
    super.dispose();
  }
}
