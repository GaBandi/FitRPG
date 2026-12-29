import 'package:material_ui/material_ui.dart';

/// Look der Spielwelt: Comic mit kräftigen Farben, dicker Tuschelinie und
/// hartem Schatten.
abstract final class ComicColors {
  static const ink = Color(0xFF1B1B2F);
  static const paper = Color(0xFFFFF6E0);
  static const card = Color(0xFFFFFFFF);
  static const muted = Color(0xFF5B5A70);
  static const yellow = Color(0xFFFFD23F);
  static const red = Color(0xFFE63946);
  static const blue = Color(0xFF3A86FF);
  static const purple = Color(0xFF9B5DE5);
  static const green = Color(0xFF4CB963);
  static const grey = Color(0xFFD9D4C5);

  static Color rarity(String id) => switch (id) {
    'epic' => purple,
    'rare' => blue,
    _ => const Color(0xFF9AA5B1),
  };
}

const _line = BorderSide(color: ComicColors.ink, width: 2.5);

ThemeData comicTheme() {
  final colors = ColorScheme.fromSeed(
    seedColor: ComicColors.yellow,
    primary: ComicColors.ink,
    onPrimary: Colors.white,
    surface: ComicColors.paper,
    onSurface: ComicColors.ink,
    error: ComicColors.red,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  const label = TextStyle(
    fontFamily: 'Roboto',
    fontSize: 16,
    fontWeight: FontWeight.w900,
  );
  final base = ThemeData(colorScheme: colors);
  return base.copyWith(
    scaffoldBackgroundColor: ComicColors.paper,
    appBarTheme: const AppBarTheme(
      backgroundColor: ComicColors.yellow,
      foregroundColor: ComicColors.ink,
      centerTitle: false,
      scrolledUnderElevation: 0,
      shape: Border(bottom: _line),
      titleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        color: ComicColors.ink,
        fontSize: 24,
        fontWeight: FontWeight.w900,
      ),
    ),
    textTheme: base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium!.copyWith(
        fontWeight: FontWeight.w900,
      ),
      titleLarge: base.textTheme.titleLarge!.copyWith(
        fontWeight: FontWeight.w900,
      ),
      titleMedium: base.textTheme.titleMedium!.copyWith(
        fontWeight: FontWeight.w900,
      ),
    ),
    cardTheme: CardThemeData(
      color: ComicColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        side: _line,
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: ComicColors.paper,
      titleTextStyle: base.textTheme.titleLarge!.copyWith(
        color: ComicColors.ink,
        fontWeight: FontWeight.w900,
      ),
      shape: RoundedRectangleBorder(
        side: _line,
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? ComicColors.grey
              : ComicColors.yellow,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? ComicColors.muted
              : ComicColors.ink,
        ),
        side: const WidgetStatePropertyAll(_line),
        shape: WidgetStatePropertyAll(shape),
        textStyle: const WidgetStatePropertyAll(label),
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: const WidgetStatePropertyAll(ComicColors.card),
        foregroundColor: const WidgetStatePropertyAll(ComicColors.ink),
        side: const WidgetStatePropertyAll(_line),
        shape: WidgetStatePropertyAll(shape),
        textStyle: const WidgetStatePropertyAll(label),
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
    ),
  );
}

/// Kasten wie ein Comic-Panel.
class ComicPanel extends StatelessWidget {
  const ComicPanel({
    super.key,
    required this.child,
    this.color = ComicColors.card,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final Color color;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Padding(
      padding: const EdgeInsets.only(right: 4, bottom: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: const [
            BoxShadow(color: ComicColors.ink, offset: Offset(4, 4)),
          ],
        ),
        child: Material(
          color: color,
          shape: RoundedRectangleBorder(side: _line, borderRadius: radius),
          clipBehavior: Clip.antiAlias,
          // Auch im dunklen Kampf lesbar.
          textStyle: Theme.of(context).textTheme.bodyMedium!
              .copyWith(color: ComicColors.ink),
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

class ComicBar extends StatelessWidget {
  const ComicBar({
    super.key,
    required this.value,
    required this.label,
    this.color = ComicColors.green,
    this.height = 18,
  });

  final double value;

  /// Für die Sprachausgabe.
  final String label;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final part = value.clamp(0.0, 1.0);
    return Semantics(
      label: label,
      value: '${(part * 100).round()} %',
      child: Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: ComicColors.grey,
          border: Border.all(color: ComicColors.ink, width: 2.5),
          borderRadius: BorderRadius.circular(height / 2),
        ),
        child: FractionallySizedBox(
          widthFactor: part,
          heightFactor: 1,
          child: ColoredBox(color: color),
        ),
      ),
    );
  }
}

/// Kleines Schild, zum Beispiel für Gold oder Level.
class ComicTag extends StatelessWidget {
  const ComicTag(this.text, {super.key, this.icon, this.color});

  final String text;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color ?? ComicColors.card,
      border: Border.all(color: ComicColors.ink, width: 2),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon case final icon?) ...[
          Icon(icon, size: 18, color: ComicColors.ink),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            text,
            style: const TextStyle(
              color: ComicColors.ink,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Zeile mit Symbol und Text.
class IconLine extends StatelessWidget {
  const IconLine(this.icon, this.text, {super.key});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
