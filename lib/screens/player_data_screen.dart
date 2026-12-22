import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/localization_service.dart';
import '../services/player_data_files.dart';
import '../services/player_data_migration.dart';
import '../theme/arcana_theme.dart';

class PlayerDataScreen extends StatefulWidget {
  const PlayerDataScreen({super.key});

  @override
  State<PlayerDataScreen> createState() => _PlayerDataScreenState();
}

class _PlayerDataScreenState extends State<PlayerDataScreen> {
  bool _busy = false;
  bool _exported = false;
  bool _failed = false;
  bool _invalidFile = false;
  bool _mergeTooLarge = false;
  PlayerDataImportResult? _result;

  Future<void> _transfer({required bool importing}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
      _invalidFile = false;
      _mergeTooLarge = false;
      _result = null;
      _exported = false;
    });
    try {
      if (importing) {
        final json = await choosePlayerDataFile();
        if (json == null) return;
        final result = await importPlayerData(json);
        if (mounted) setState(() => _result = result);
      } else {
        downloadPlayerData(await exportPlayerData());
        if (mounted) setState(() => _exported = true);
      }
    } on PlayerDataMergeTooLarge {
      if (mounted) setState(() => _mergeTooLarge = true);
    } on FormatException {
      if (mounted) {
        setState(() {
          _failed = true;
          _invalidFile = importing;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final showOtherAddress =
        isStudioTarget || const bool.fromEnvironment('ARCANA_STUDIO_ACCEPTED');
    final german =
        context.watch<LocalizationService>().currentLocale.languageCode == 'de';
    String t(String en, String de) => german ? de : en;
    final theme = Theme.of(context).textTheme;
    final result = _result;
    final status = <String>[];
    if (result != null) {
      status.add(t('Player data imported.', 'Spieldaten importiert.'));
      status.add(switch (result.match) {
        'imported' => t(
          'Saved match state imported.',
          'Spielstand übernommen.',
        ),
        'cleared' => t(
          'Your cleared match state was imported.',
          'Dein gelöschter Spielstand wurde übernommen.',
        ),
        'kept' => t(
          'Your existing match or cleared save was kept.',
          'Dein vorhandenes oder bewusst gelöschtes Spiel wurde beibehalten.',
        ),
        _ => t(
          'The file contained no saved match.',
          'Die Datei enthielt kein gespeichertes Spiel.',
        ),
      });
      status.add(switch (result.language) {
        'imported' => t(
          'Language preference imported.',
          'Spracheinstellung übernommen.',
        ),
        'kept' => t(
          'Your existing language preference was kept.',
          'Deine bisherige Spracheinstellung wurde beibehalten.',
        ),
        _ => t(
          'The file contained no language preference.',
          'Die Datei enthielt keine Spracheinstellung.',
        ),
      });
      status.add(
        t(
          '${result.scores} high scores saved.',
          '${result.scores} Bestenlisteneinträge gespeichert.',
        ),
      );
    } else if (_exported) {
      status.add(
        !showOtherAddress
            ? t(
                'Your download is ready. Keep the file in a safe place.',
                'Dein Download ist bereit. Bewahre die Datei sicher auf.',
              )
            : t(
                'Your download is ready. Keep the file and import it at the other Arcana address.',
                'Dein Download ist bereit. Bewahre die Datei auf und importiere sie unter der anderen Arcana-Adresse.',
              ),
      );
    } else if (_mergeTooLarge) {
      status.add(
        t(
          'Together with your existing data, this file exceeds the 1 MiB export limit. Choose a smaller file.',
          'Zusammen mit deinen vorhandenen Spieldaten überschreitet diese Datei die Exportgrenze von 1 MiB. Wähle eine kleinere Datei.',
        ),
      );
    } else if (_failed) {
      status.add(
        _invalidFile
            ? t(
                'This is not a valid Arcana player data file. Choose a valid export and try again.',
                'Diese Datei enthält keine gültigen Arcana-Spieldaten. Wähle eine gültige Exportdatei und versuche es erneut.',
              )
            : t(
                'The transfer could not be completed. Keep your file and try again when browser storage is available.',
                'Die Übertragung konnte nicht abgeschlossen werden. Bewahre deine Datei auf und versuche es erneut, sobald der Browserspeicher verfügbar ist.',
              ),
      );
    }

    final importLabel = t('Import player data', 'Spieldaten importieren');
    final exportLabel = t('Export player data', 'Spieldaten exportieren');
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _busy ? null : returnToGame,
                      icon: const Icon(Icons.arrow_back),
                      label: Text(t('Back to Arcana', 'Zurück zu Arcana')),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    header: true,
                    child: Text(
                      t(
                        'Move your Arcana data',
                        'Arcana-Spieldaten übertragen',
                      ),
                      style: theme.headlineMedium?.copyWith(
                        color: ArcanaTheme.gold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    !showOtherAddress
                        ? t(
                            'Download your saved match, high scores and language as a file, or import a file you saved earlier. Close other Arcana tabs first.',
                            'Lade deinen Spielstand, deine Bestenliste und deine Spracheinstellungen als Datei herunter oder importiere eine gespeicherte Datei. Schließe vorher alle anderen Arcana-Tabs.',
                          )
                        : t(
                            'Your saved match, high scores and language are stored in this browser. Download a file on your old Arcana address and import it on the new address. Close other Arcana tabs while transferring. The file stays on your device.',
                            'Dein gespeichertes Spiel, deine Bestenliste und deine Sprache werden in diesem Browser gespeichert. Lade die Datei unter deiner alten Arcana-Adresse herunter und importiere sie unter der neuen. Schließe während der Übertragung andere Arcana-Tabs. Die Datei bleibt auf deinem Gerät.',
                          ),
                    style: theme.bodyLarge,
                  ),
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _transfer(importing: isStudioTarget),
                    icon: Icon(
                      isStudioTarget ? Icons.upload_file : Icons.download,
                    ),
                    label: Text(isStudioTarget ? importLabel : exportLabel),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _transfer(importing: !isStudioTarget),
                    icon: Icon(
                      isStudioTarget ? Icons.download : Icons.upload_file,
                    ),
                    label: Text(isStudioTarget ? exportLabel : importLabel),
                  ),
                  if (showOtherAddress) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _busy ? null : openOtherRecoveryPage,
                      icon: const Icon(Icons.arrow_forward),
                      label: Text(
                        isStudioTarget
                            ? t(
                                'Open original Arcana recovery',
                                'Datentransfer im bisherigen Arcana öffnen',
                              )
                            : t(
                                'Open new Arcana recovery',
                                'Datentransfer im neuen Arcana öffnen',
                              ),
                      ),
                    ),
                  ],
                  if (_busy) const LinearProgressIndicator(),
                  if (status.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: ArcanaTheme.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _failed || _mergeTooLarge
                                ? ArcanaTheme.danger
                                : ArcanaTheme.line,
                          ),
                        ),
                        child: Text(
                          status.join('\n'),
                          style: theme.bodyMedium?.copyWith(
                            color: _failed || _mergeTooLarge
                                ? ArcanaTheme.danger
                                : ArcanaTheme.parchment,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
