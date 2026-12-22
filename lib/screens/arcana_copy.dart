import '../services/localization_service.dart';

String arcanaCopy(LocalizationService loc, String key) {
  final language = loc.currentLocale.languageCode;
  final words = _copy[key];
  if (words == null) return loc.translate(key);
  return language == 'de' ? words.$2 : words.$1;
}

const _copy = <String, (String, String)>{
  'subtitle': ('The Game of Prophecy', 'Das Spiel der Prophezeiung'),
  'pitch': (
    'Predict how many tricks you will win, then play to make it exact.',
    'Sage voraus, wie viele Stiche du machst. Spiele dann so, dass deine Vorhersage aufgeht.',
  ),
  'return_to_table': ('Continue match', 'Spiel fortsetzen'),
  'new_match': ('New match', 'Neues Spiel'),
  'play': ('Play', 'Spielen'),
  'how_to_play': ('How to play', 'Spielanleitung'),
  'records': ('Classic records', 'Klassische Bestenliste'),
  'player_data': ('Player data', 'Spieldaten'),
  'records_empty': (
    'Finish a Classic match to set your first record on this device.',
    'Beende ein klassisches Spiel, um deinen ersten Rekord auf diesem Gerät zu setzen.',
  ),
  'load_failed': (
    'Could not load scores.',
    'Punktestände konnten nicht geladen werden.',
  ),
  'language': ('Language', 'Sprache'),
  'optional_name': ('Name (optional)', 'Name (optional)'),
  'name_hint': (
    'A name saves your Classic score.',
    'Mit einem Namen wird dein klassischer Punktestand gespeichert.',
  ),
  'table_size': ('Players including you', 'Spieler inklusive dir'),
  'length': ('Match length', 'Spiellänge'),
  'quick': ('Quick', 'Kurz'),
  'classic': ('Classic', 'Klassisch'),
  'five_rounds': ('5 rounds', '5 Runden'),
  'full_rounds': ('{rounds} rounds', '{rounds} Runden'),
  'fast_pace': ('Quick turns', 'Schnelle Züge'),
  'fast_pace_hint': (
    'Shorter pauses between turns.',
    'Kürzere Pausen zwischen den Zügen.',
  ),
  'home': ('Back to lobby', 'Zurück zur Lobby'),
  'saving_match': (
    'Saving match progress...',
    'Spielstand wird gespeichert...',
  ),
  'retry_save': ('Try saving again', 'Erneut speichern'),
  'save_unavailable': (
    'Match storage is unavailable. Recent progress may not be saved.',
    'Der Spielstand lässt sich gerade nicht speichern. Deine letzten Züge könnten verloren gehen.',
  ),
  'return_failed': (
    'This match could not be restored. You can start a new one.',
    'Dieses Spiel konnte nicht wiederhergestellt werden. Du kannst ein neues starten.',
  ),
  'replace_title': ('Start a new match?', 'Neues Spiel starten?'),
  'replace_copy': (
    'Starting a new match will replace your saved one.',
    'Wenn du ein neues Spiel startest, wird dein gespeichertes Spiel ersetzt.',
  ),
  'cancel': ('Cancel', 'Abbrechen'),
  'scores': ('Scores', 'Punkte'),
  'round_history': ('Round history', 'Rundenverlauf'),
  'round_number': ('Round {round}', 'Runde {round}'),
  'history_empty': (
    'Round scores will appear here after the first round.',
    'Nach der ersten Runde erscheinen hier die Ergebnisse.',
  ),
  'you': ('You', 'Du'),
  'you_suffix': ('(you)', '(du)'),
  'player': ('Player', 'Spieler'),
  'points': ('Points', 'Punkte'),
  'predicted': ('Predicted', 'Vorhersage'),
  'won': ('Won', 'Gewonnen'),
  'change': ('Change', 'Änderung'),
  'tie': ('{players} tie for first', '{players} teilen sich den ersten Platz'),
  'and': ('and', 'und'),
  'winner': ('{player} wins', '{player} gewinnt'),
  'you_win': ('You win', 'Du gewinnst'),
  'your_score': ('Your score', 'Deine Punkte'),
  'stats_exact': (
    '{exact} of {total} prophecies exact',
    '{exact} von {total} Prophezeiungen erfüllt',
  ),
  'goal': (
    'Before each round, say exactly how many tricks you expect to win. A trick is one card from each player.',
    'Sage vor jeder Runde voraus, wie viele Stiche du machen wirst. Bei einem Stich spielt jeder eine Karte.',
  ),
  'deal_header': ('The deal and trump', 'Karten und Trumpf'),
  'deal': (
    'You get one card in the first round and one more each round after that. A revealed suit card sets trump. If it is Arcanum, the dealer chooses. If it is Shadow, or the deck is empty, there is no trump.',
    'In der ersten Runde bekommst du eine Karte, in jeder weiteren eine mehr. Die Farbe der aufgedeckten Karte ist Trumpf. Bei einem Arcanum wählt der Geber die Trumpffarbe. Bei einem Schatten oder einem leeren Stapel gibt es keinen Trumpf.',
  ),
  'bid_header': ('Make your prophecy', 'Gib deine Prophezeiung ab'),
  'bid': (
    'Choose any number from zero to the number of cards in your hand. The dealer bids last and cannot make the sum of all bids equal the number of tricks in the round.',
    'Wähle eine Zahl zwischen null und der Anzahl deiner Handkarten. Der Geber sagt zuletzt an. Die Summe aller Ansagen darf dann nicht der Zahl der Stiche entsprechen.',
  ),
  'trick_header': ('Play a trick', 'Spiele einen Stich'),
  'trick': (
    'Follow the led suit if you have it. You can always play Arcanum or Shadow. Ignore opening Shadows when finding the lead. If the first other card is Arcanum, any suit can be played.',
    'Bediene die angespielte Farbe, wenn du sie hast. Arcanum und Schatten darfst du immer spielen. Schatten zu Beginn legen keine Farbe fest. Ist die erste andere Karte ein Arcanum, ist jede Farbe erlaubt.',
  ),
  'leader': (
    'The first Arcanum wins. Otherwise the highest trump wins, or the highest card of the led suit when nobody plays trump. If everyone plays Shadow, the first Shadow wins. The winner leads the next trick.',
    'Das erste Arcanum gewinnt. Sonst gewinnt der höchste Trumpf. Spielt niemand Trumpf, gewinnt die höchste Karte der angespielten Farbe. Spielen alle Schatten, gewinnt der erste Schatten. Wer gewinnt, spielt zum nächsten Stich aus.',
  ),
  'score_correct_text': (
    'An exact prophecy earns 20 points plus 10 per trick won.',
    'Für eine genaue Prophezeiung gibt es 20 Punkte plus 10 pro gewonnenem Stich.',
  ),
  'score_failed_text': (
    'A missed prophecy costs 10 points for each trick above or below the prediction.',
    'Für jeden Stich über oder unter deiner Ansage verlierst du 10 Punkte.',
  ),
  'exact_example': (
    'Predict 2 and win 2: +40 points.',
    '2 angesagt und 2 gewonnen: +40 Punkte.',
  ),
  'miss_example': (
    'Predict 2 and win 1: −10 points.',
    '2 angesagt und 1 gewonnen: −10 Punkte.',
  ),
};
