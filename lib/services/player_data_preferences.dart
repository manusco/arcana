import 'score_hostname_native.dart'
    if (dart.library.js_interop) 'score_hostname_web.dart';

// The old origin retains its original preference key. On the shared studio
// origin, other Flutter games must not share Arcana's language setting.
String get languagePreferenceKey => Uri.base.path.startsWith('/play/arcana/')
    ? 'arcana_language_code'
    : 'language_code';

String get highScorePreferenceKey {
  final hostname = scoreHostname;
  if (hostname.contains('localhost') || hostname.contains('127.0.0.1')) {
    return 'arcana_high_scores_dev';
  }
  if (hostname.contains('staging')) return 'arcana_high_scores_staging';
  return 'arcana_high_scores_prod';
}
