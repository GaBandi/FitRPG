import 'package:material_ui/material_ui.dart';

/// Look der Spielwelt: düsterer Comic. Fast schwarze Nacht, knochenhelle
/// Schrift, dazu Fackelgold und Blutrot als Akzente.
abstract final class ComicColors {
  /// Schwarze Kontur und Schlagschatten, auch Schrift auf [yellow]. Für
  /// normale Schrift ist es zu dunkel, dafür gibt es [text].
  static const ink = Color(0xFF07060A);
  static const text = Color(0xFFEFE8D8);
  static const muted = Color(0xFFB0A7BC);

  /// Hintergrund, Kasten und der Rand darum.
  static const paper = Color(0xFF121018);
  static const card = Color(0xFF211D2B);
  static const line = Color(0xFF4F465F);
  static const grey = Color(0xFF38324A);

  static const yellow = Color(0xFFE9AE3F);
  static const red = Color(0xFFF0605F);
  static const blue = Color(0xFF5B8FD9);
  static const purple = Color(0xFFA474DC);
  static const green = Color(0xFF6BA85A);

  /// Getönte Kästen. [lit] hebt die aktuelle Wahl hervor.
  static const lit = Color(0xFF43331A);
  static const amber = Color(0xFF33291A);
  static const violet = Color(0xFF2D2242);
  static const moss = Color(0xFF1E3029);
  static const blood = Color(0xFF3A1B23);

  static Color rarity(String id) => switch (id) {
    'epic' => const Color(0xFF8348C4),
    'rare' => const Color(0xFF2F68B5),
    _ => const Color(0xFF666072),
  };

  /// Lesbare Schrift auf [background].
  static Color on(Color background) =>
      background.computeLuminance() > .2 ? ink : text;

  static Color _edge(Color background) => switch (background) {
    card => line,
    lit => yellow,
    _ => Color.lerp(background, text, .28)!,
  };
}

const _outline = BorderSide(color: ComicColors.ink, width: 2.5);
const _edge = BorderSide(color: ComicColors.line, width: 2);

ThemeData comicTheme() {
  final colors = ColorScheme.fromSeed(
    seedColor: ComicColors.yellow,
    brightness: Brightness.dark,
    primary: ComicColors.yellow,
    onPrimary: ComicColors.ink,
    secondaryContainer: ComicColors.lit,
    onSecondaryContainer: ComicColors.yellow,
    surface: ComicColors.paper,
    onSurface: ComicColors.text,
    onSurfaceVariant: ComicColors.muted,
    outline: ComicColors.line,
    error: ComicColors.red,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  final box = RoundedRectangleBorder(
    side: _edge,
    borderRadius: BorderRadius.circular(16),
  );
  const label = TextStyle(
    fontFamily: 'Roboto',
    fontSize: 16,
    fontWeight: FontWeight.w900,
  );
  final base = ThemeData(colorScheme: colors);
  final text = base.textTheme;
  final titleLarge = text.titleLarge!.copyWith(fontWeight: FontWeight.w900);
  ButtonStyle button({
    required Color background,
    required Color foreground,
    required BorderSide side,
  }) => ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled) ? ComicColors.paper : background,
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled) ? ComicColors.muted : foreground,
    ),
    side: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled) ? _edge : side,
    ),
    shape: WidgetStatePropertyAll(shape),
    textStyle: const WidgetStatePropertyAll(label),
    minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    ),
  );
  return base.copyWith(
    scaffoldBackgroundColor: ComicColors.paper,
    appBarTheme: const AppBarTheme(
      backgroundColor: ComicColors.ink,
      foregroundColor: ComicColors.text,
      centerTitle: false,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: Color(0xFF8E2430), width: 2.5)),
      titleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        color: ComicColors.text,
        fontSize: 24,
        fontWeight: FontWeight.w900,
      ),
    ),
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium!.copyWith(
        fontWeight: FontWeight.w900,
      ),
      titleLarge: titleLarge,
      titleMedium: text.titleMedium!.copyWith(fontWeight: FontWeight.w900),
    ),
    cardTheme: CardThemeData(
      color: ComicColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: box,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: ComicColors.paper,
      titleTextStyle: titleLarge.copyWith(color: ComicColors.text),
      shape: box,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: ComicColors.grey,
      contentTextStyle: TextStyle(
        fontFamily: 'Roboto',
        color: ComicColors.text,
        fontSize: 15,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: button(
        background: ComicColors.yellow,
        foreground: ComicColors.ink,
        side: _outline,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button(
        background: ComicColors.card,
        foreground: ComicColors.text,
        side: const BorderSide(color: Color(0xFF7C7090), width: 2),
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
          shape: RoundedRectangleBorder(
            side: BorderSide(color: ComicColors._edge(color), width: 2),
            borderRadius: radius,
          ),
          clipBehavior: Clip.antiAlias,
          textStyle: Theme.of(context).textTheme.bodyMedium!
              .copyWith(color: ComicColors.text),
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
          color: ComicColors.ink,
          border: Border.all(color: ComicColors.line, width: 2),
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
  Widget build(BuildContext context) {
    final fill = color ?? ComicColors.grey;
    final ink = ComicColors.on(fill);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: ComicColors.ink, width: 2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon case final icon?) ...[
            Icon(icon, size: 18, color: ink),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              style: TextStyle(color: ink, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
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
