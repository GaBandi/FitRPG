import 'package:material_ui/material_ui.dart';

import 'features/home/home_screen.dart';

class FitnessRpgApp extends StatelessWidget {
  const FitnessRpgApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fitness RPG',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: const HomeScreen(),
    );
  }

  static ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF2F6B4F),
      brightness: brightness,
    ),
  );
}
