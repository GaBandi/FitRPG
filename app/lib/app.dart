import 'package:material_ui/material_ui.dart';

import 'core/comic.dart';
import 'features/home/home_screen.dart';

class FitnessRpgApp extends StatelessWidget {
  const FitnessRpgApp({super.key, this.home = const HomeScreen()});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fitness RPG',
      debugShowCheckedModeBanner: false,
      theme: comicTheme(),
      home: home,
    );
  }
}
