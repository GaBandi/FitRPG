import 'package:material_ui/material_ui.dart';

import 'motion/exercise.dart';

/// Wahl der Übung vor einem Kampf.
class ExercisePicker extends StatelessWidget {
  const ExercisePicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final Exercise selected;
  final ValueChanged<Exercise> onSelected;

  @override
  Widget build(BuildContext context) => SegmentedButton<Exercise>(
    // Alle Namen sollen auch auf schmalen Handys in eine Zeile passen.
    showSelectedIcon: false,
    style: const ButtonStyle(
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6)),
    ),
    segments: [
      for (final e in exercises)
        ButtonSegment(
          value: e,
          label: FittedBox(fit: BoxFit.scaleDown, child: Text(e.plural)),
        ),
    ],
    selected: {selected},
    onSelectionChanged: (s) => onSelected(s.single),
  );
}
