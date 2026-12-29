import 'package:material_ui/material_ui.dart';

/// Einstieg in die Übungen. Platzhalter, bis der Kamera-Prototyp einzieht.
class TrainingScreen extends StatelessWidget {
  const TrainingScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Training')),
    body: const Center(child: Text('Hier kommt die Kamera hin.')),
  );
}
