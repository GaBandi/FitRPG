import 'package:material_ui/material_ui.dart';

/// Schrift für Überschriften, Zahlen und Knöpfe.
const displayFont = 'Barlow Condensed';

/// Look „Glut und Eisen“: moderne Fitness-App in Graphit mit glühendem Orange,
/// dazu Schilde, Nieten und die gezeichneten Figuren mit schwarzer Kontur.
abstract final class ComicColors {
  /// Schwarze Kontur, auch Schrift auf [ember] und [yellow]. Für normale
  /// Schrift ist es zu dunkel, dafür gibt es [text].
  static const ink = Color(0xFF0B0C0E);
  static const text = Color(0xFFF4F2EE);
  static const muted = Color(0xFFA9ABB3);

  /// Hintergrund, Kachel und feine Linien.
  static const paper = Color(0xFF101114);
  static const card = Color(0xFF212329);
  static const line = Color(0xFF454954);
  static const grey = Color(0xFF30333B);

  /// Die eine Akzentfarbe: Knöpfe, Fortschritt, Auswahl.
  static const ember = Color(0xFFFF7A3C);

  /// Nur für Gold und Belohnungen.
  static const yellow = Color(0xFFFFC94A);
  static const red = Color(0xFFFF5C5C);
  static const blue = Color(0xFF55C2FF);
  static const purple = Color(0xFFB08AF0);
  static const green = Color(0xFF5FCE7A);

  /// Getönte Kacheln. [lit] hebt die aktuelle Wahl hervor.
  static const lit = Color(0xFF3E261B);
  static const amber = Color(0xFF332B1C);
  static const violet = Color(0xFF292636);
  static const moss = Color(0xFF1D2D28);
  static const blood = Color(0xFF371D20);

  static Color rarity(String id) => switch (id) {
    'epic' => const Color(0xFF7A4CC0),
    'rare' => const Color(0xFF2B6CA8),
    _ => const Color(0xFF50545F),
  };

  /// Lesbare Schrift auf [background].
  static Color on(Color background) =>
      background.computeLuminance() > .2 ? ink : text;
}

/// Kleine Überschrift in Versalien, wie auf einem Trainingsgerät.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color = ComicColors.muted});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    semanticsLabel: text,
    style: TextStyle(
      fontFamily: displayFont,
      color: color,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.2,
    ),
  );
}

ThemeData comicTheme() {
  final colors = ColorScheme.fromSeed(
    seedColor: ComicColors.ember,
    brightness: Brightness.dark,
    primary: ComicColors.ember,
    onPrimary: ComicColors.ink,
    secondaryContainer: ComicColors.lit,
    onSecondaryContainer: ComicColors.ember,
    surface: ComicColors.paper,
    onSurface: ComicColors.text,
    onSurfaceVariant: ComicColors.muted,
    outline: ComicColors.line,
    error: ComicColors.red,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  final box = RoundedRectangleBorder(borderRadius: BorderRadius.circular(22));
  const label = TextStyle(
    fontFamily: displayFont,
    fontSize: 21,
    height: 1.1,
    fontWeight: FontWeight.w800,
    letterSpacing: .3,
  );
  final base = ThemeData(colorScheme: colors, fontFamily: 'Barlow');
  final text = base.textTheme;
  TextStyle display(TextStyle? style, double size) => style!.copyWith(
    fontFamily: displayFont,
    fontSize: size,
    height: 1.05,
    fontWeight: FontWeight.w800,
    letterSpacing: 0,
  );
  final titleLarge = display(text.titleLarge, 26);
  ButtonStyle button(Color background, Color foreground) => ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled) ? ComicColors.card : background,
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled) ? ComicColors.muted : foreground,
    ),
    side: const WidgetStatePropertyAll(BorderSide.none),
    shape: WidgetStatePropertyAll(shape),
    textStyle: const WidgetStatePropertyAll(label),
    minimumSize: const WidgetStatePropertyAll(Size(48, 50)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 18, vertical: 11),
    ),
  );
  return base.copyWith(
    scaffoldBackgroundColor: ComicColors.paper,
    appBarTheme: AppBarTheme(
      backgroundColor: ComicColors.paper,
      foregroundColor: ComicColors.text,
      centerTitle: false,
      scrolledUnderElevation: 0,
      titleTextStyle: titleLarge.copyWith(
        color: ComicColors.text,
        fontSize: 32,
      ),
    ),
    textTheme: text.copyWith(
      displayMedium: display(text.displayMedium, 64),
      headlineMedium: display(text.headlineMedium, 36),
      titleLarge: titleLarge,
      titleMedium: display(text.titleMedium, 21),
      bodyMedium: text.bodyMedium!.copyWith(fontSize: 15),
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
        fontFamily: 'Barlow',
        color: ComicColors.text,
        fontSize: 15,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF17181C),
      surfaceTintColor: Colors.transparent,
      indicatorColor: ComicColors.lit,
      height: 68,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 26,
          color: s.contains(WidgetState.selected)
              ? ComicColors.ember
              : ComicColors.muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Barlow',
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: s.contains(WidgetState.selected)
              ? ComicColors.ember
              : ComicColors.muted,
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        side: const WidgetStatePropertyAll(BorderSide(color: ComicColors.line)),
        shape: WidgetStatePropertyAll(shape),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: button(ComicColors.ember, ComicColors.ink).copyWith(
        backgroundBuilder: (_, states, child) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: states.contains(WidgetState.disabled)
                ? null
                : emberGradient,
          ),
          child: child,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button(ComicColors.grey, ComicColors.text),
    ),
  );
}

const emberGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFFFF8A4C), Color(0xFFF05A26)],
);

/// Kachel mit weichem Verlauf.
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
    final radius = BorderRadius.circular(22);
    final lit = color == ComicColors.lit;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, .045)!, color],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: lit ? ComicColors.ember : const Color(0x14FFFFFF),
            width: lit ? 2 : 1,
          ),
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
    );
  }
}

class ComicBar extends StatelessWidget {
  const ComicBar({
    super.key,
    required this.value,
    required this.label,
    this.color = ComicColors.green,
    this.height = 12,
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
          borderRadius: BorderRadius.circular(height / 2),
        ),
        child: FractionallySizedBox(
          widthFactor: part,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(height / 2),
            ),
          ),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: fill,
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
              style: TextStyle(
                fontFamily: displayFont,
                color: ink,
                fontSize: 18,
                height: 1.15,
                fontWeight: FontWeight.w800,
              ),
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
        Icon(icon, color: ComicColors.ember),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
