import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import 'stretch.dart';
import 'stretch_camera_screen.dart';
import 'stretch_painters.dart';

/// Auswahl der Dehnübung. Schließt sich mit `true`, wenn eine Übung auf beiden
/// Seiten voll gehalten wurde. Verbucht selbst nichts.
class StretchScreen extends StatefulWidget {
  const StretchScreen({super.key});

  static Route<bool> route() =>
      MaterialPageRoute<bool>(builder: (_) => const StretchScreen());

  @override
  State<StretchScreen> createState() => _StretchScreenState();
}

class _StretchScreenState extends State<StretchScreen> {
  Stretch _stretch = stretches.first;

  Future<void> _start() async {
    final navigator = Navigator.of(context);
    final done = await navigator.push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => StretchCameraScreen(stretch: _stretch),
      ),
    );
    if (done == true && mounted) navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: comicTheme(),
    child: Scaffold(
      appBar: AppBar(title: const Text('Dehnen')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      for (final (i, s) in stretches.indexed) ...[
                        if (i > 0) const SizedBox(width: 12),
                        Expanded(child: _card(s)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  IconLine(Icons.accessibility_new, _stretch.guide),
                  IconLine(Icons.phone_iphone, _stretch.placeHint),
                  const IconLine(
                    Icons.timelapse,
                    'Halte jede Seite 20 Sekunden ruhig. Wackelst du, wartet '
                    'der Kreis. Tiefer bringt nichts extra.',
                  ),
                  const IconLine(
                    Icons.favorite_outline,
                    'Geh nur so weit, wie es angenehm zieht. Bei Schmerzen '
                    'hör sofort auf.',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Dehnen starten'),
                  onPressed: _start,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _card(Stretch stretch) {
    final chosen = stretch == _stretch;
    return Semantics(
      button: true,
      selected: chosen,
      child: ComicPanel(
        color: chosen ? ComicColors.yellow : ComicColors.card,
        padding: const EdgeInsets.all(12),
        onTap: () => setState(() => _stretch = stretch),
        child: Column(
          children: [
            SizedBox(
              height: 170,
              width: double.infinity,
              child: CustomPaint(painter: StretchFigure(stretch.id)),
            ),
            const SizedBox(height: 8),
            FittedBox(
              child: Text(
                stretch.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
