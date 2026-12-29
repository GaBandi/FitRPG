import 'package:material_ui/material_ui.dart';

/// Einstieg in die Karte. Platzhalter, bis die Spielwelt einzieht.
class WorldScreen extends StatelessWidget {
  const WorldScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Karte')),
    body: const Center(child: Text('Hier kommt die Spielwelt hin.')),
  );
}
