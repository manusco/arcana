import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'viewmodels/game_viewmodel.dart';
import 'services/localization_service.dart';
import 'screens/game_screen.dart';
import 'theme/arcana_theme.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => GameViewModel()),
        ChangeNotifierProvider(create: (_) => LocalizationService()),
      ],
      child: MaterialApp(
        title: 'Arcana',
        debugShowCheckedModeBanner: false,
        theme: ArcanaTheme.dark,
        home: const GameScreen(),
      ),
    );
  }
}
