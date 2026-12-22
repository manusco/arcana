import 'package:arcana/screens/player_data_screen.dart';
import 'package:arcana/services/localization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('legacy recovery preserves file transfer before cutover', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => LocalizationService(),
        child: const MaterialApp(home: PlayerDataScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Import player data'), findsOneWidget);
    expect(find.text('Export player data'), findsOneWidget);
    const accepted = bool.fromEnvironment('ARCANA_STUDIO_ACCEPTED');
    expect(
      find.text('Open new Arcana recovery'),
      accepted ? findsOneWidget : findsNothing,
    );
    expect(
      find.textContaining('new address'),
      accepted ? findsOneWidget : findsNothing,
    );
  });
}
