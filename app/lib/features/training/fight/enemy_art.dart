import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'fight_colors.dart';
import 'fight_painters.dart';

const _folder = 'assets/enemies/';

/// Vorhandene Bilder in `assets/enemies/`, Name ohne Endung zu Pfad.
final enemyImagesProvider = FutureProvider<Map<String, String>>((ref) async {
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  return {
    for (final path in manifest.listAssets())
      if (path.startsWith(_folder) && RegExp(r'\.(png|webp)$').hasMatch(path))
        path.substring(_folder.length, path.lastIndexOf('.')): path,
  };
});

/// Gegner ohne eigenes Bild leihen sich vorerst eines und bekommen eine andere
/// Färbung. Sobald `<id>.webp` da ist, gilt das.
final _borrowed = <String, (String, ColorFilter)>{
  'dornwolf': ('muskelkater', _tint(.12, .8, .95, 1.25)),
  'knochenwaechter': ('plankenstein', _tint(.1, 1.5, 1.4, 1.15)),
  'steintroll': ('beinhard', _tint(.12, 1.05, 1.02, .95)),
  'massemammut': ('beinhard', _tint(.25, .8, 1.05, 1.35)),
  'hohlkoenig': ('beinhard', _tint(.2, .85, .45, 1.3)),
};

/// Farben auf den Anteil [keep] ausbleichen, dann je Kanal verstärken.
ColorFilter _tint(double keep, double r, double g, double b) {
  final grey = [
    for (final l in [.3, .59, .11]) l * (1 - keep),
  ];
  return ColorFilter.matrix([
    for (final (row, gain) in [(0, r), (1, g), (2, b)]) ...[
      for (var i = 0; i < 3; i++) gain * (grey[i] + (i == row ? keep : 0)),
      0,
      0,
    ],
    0, 0, 0, 1, 0, //
  ]);
}

/// Kennung des Bilds, mit dem [id] gezeigt wird.
String _look(Map<String, String> images, String id) =>
    images.containsKey(id) ? id : _borrowed[id]?.$1 ?? id;

/// Eigene Bilder für Angriff und Treffer, falls es sie gibt.
List<String> actionImages(Map<String, String> images, String id) => [
  for (final action in ['angriff', 'treffer'])
    ?images['${_look(images, id)}_$action'],
];

/// Ein Gegner: sein Bild aus `assets/enemies/`, sonst eine Zeichnung.
///
/// Alle Bewegungen entstehen aus dem einen Bild. [hurt], [attack] und [mock]
/// laufen nach einem Ereignis von 1 auf 0 zurück.
class EnemyArt extends ConsumerWidget {
  const EnemyArt(
    this.id, {
    super.key,
    this.hurt = 0,
    this.attack = 0,
    this.windUp = 0,
    this.blocked = false,
    this.toHero = const Offset(1, 0),
    this.beaten = false,
    this.power = .5,
    this.mock = 0,
    this.breath,
  });

  final String id;
  final double hurt, attack;

  /// Ausholen, wächst vor dem Angriff von 0 auf 1.
  final double windUp;

  /// Der Angriff prallt an dir ab.
  final bool blocked;

  /// Richtung, in der du stehst.
  final Offset toHero;

  /// Wucht des Treffers von 0 bis 1.
  final double power;

  /// Spott über eine Wiederholung, die nicht zählt.
  final double mock;

  /// Uhr in Sekunden fürs Atmen, `null` lässt den Gegner stillstehen.
  final double? breath;
  final bool beaten;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final images = ref.watch(enemyImagesProvider).value;
    if (images == null) return const SizedBox.expand();
    final figure = _figure(images);
    final breath = this.breath;
    if (breath == null) return figure;
    // Langsam wie ruhiger Atem: ein Zug dauert gut drei Sekunden.
    final air = sin(breath * 2 * pi / 3.2);
    final wag = sin(mock * pi * 6) * mock;
    // Der Schlag trifft schnell und klingt langsam aus.
    final past = 1 - attack;
    final strike = attack == 0
        ? 0.0
        : (past < .18 ? past / .18 : pow(1 - (past - .18) / .82, 2)) *
              (blocked ? .55 : 1.0);
    final shiver = windUp > .5 ? sin(breath * 70) * .012 * windUp : 0.0;
    final side = toHero.dx == 0 ? 0 : 1;
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        if (windUp > 0) CustomPaint(painter: _RagePainter(windUp)),
        if (hurt > 0)
          CustomPaint(
            painter: _ImpactPainter(hurt: hurt, power: power),
          ),
        FractionalTranslation(
          translation:
              toHero * (.38 * strike - .09 * windUp - .14 * power * hurt) +
              Offset(shiver, -.07 * (sin(mock * pi * 3) * mock).abs()),
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform:
                Matrix4.rotationZ(
                  .025 * sin(breath * 2 * pi / 6.4) +
                      .13 * wag -
                      .22 * power * hurt +
                      side * (.2 * strike - .13 * windUp),
                )..multiply(
                  Matrix4.diagonal3Values(
                    1 - .02 * air + .05 * windUp + .3 * strike,
                    1 + .045 * air - .1 * windUp + .3 * strike,
                    1,
                  ),
                ),
            // Der helle Rand muss so nur bei neuem Aussehen neu entstehen.
            // Die Bilder schauen nach links, du stehst quer aber rechts.
            child: RepaintBoundary(
              child: Transform.flip(flipX: side == 1, child: figure),
            ),
          ),
        ),
      ],
    );
  }

  Widget _figure(Map<String, String> images) {
    final look = _look(images, id);
    final fallen = beaten ? images['${look}_besiegt'] : null;
    // Eigene Bilder für Treffer und Angriff sind möglich, aber nicht nötig.
    final action = hurt > .15
        ? images['${look}_treffer']
        : windUp > .5 || attack > .15
        ? images['${look}_angriff']
        : null;
    final path = fallen ?? action ?? images[look];
    if (path == null) {
      return _RimLight(
        CustomPaint(
          size: Size.infinite,
          painter: MooslingPainter(hurt: hurt, attack: attack, beaten: beaten),
        ),
      );
    }
    Widget image = Image.asset(
      path,
      fit: BoxFit.contain,
      alignment: Alignment.bottomCenter,
      gaplessPlayback: true,
      color: hurt > 0 ? Colors.white.withValues(alpha: hurt * .55) : null,
      colorBlendMode: BlendMode.srcATop,
    );
    if (look != id) {
      image = ColorFiltered(colorFilter: _borrowed[id]!.$2, child: image);
    }
    if (beaten && fallen == null) {
      image = ColorFiltered(
        colorFilter: _tint(0, 1, 1, 1),
        child: Transform.rotate(angle: .35, child: image),
      );
    }
    return Center(
      child: Transform.translate(
        offset: Offset(sin(hurt * pi * 5) * 8 * hurt, 0),
        child: Transform.scale(
          alignment: Alignment.bottomCenter,
          scaleX: 1 + .1 * hurt,
          scaleY: 1 - .1 * hurt,
          child: _RimLight(image),
        ),
      ),
    );
  }
}

/// Roter Schein, solange der Gegner ausholt.
class _RagePainter extends CustomPainter {
  const _RagePainter(this.windUp);

  final double windUp;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide * (.45 + .3 * windUp),
    );
    canvas.drawOval(
      area,
      Paint()
        ..shader = RadialGradient(
          stops: const [.3, 1],
          colors: [
            FightColors.blood.withValues(alpha: .85 * windUp),
            FightColors.blood.withValues(alpha: 0),
          ],
        ).createShader(area),
    );
  }

  @override
  bool shouldRepaint(_RagePainter old) => old.windUp != windUp;
}

/// Was der Angriff bei dir anrichtet: Kratzer über deinem Bild oder ein Schild,
/// an dem er abprallt. [attack] läuft von 1 auf 0, der Angriff kommt aus
/// der Gegenrichtung von [toHero].
class StrikePainter extends CustomPainter {
  const StrikePainter({
    required this.attack,
    required this.blocked,
    required this.toHero,
  });

  final double attack;
  final bool blocked;
  final Offset toHero;

  @override
  void paint(Canvas canvas, Size size) {
    final past = 1 - attack;
    if (attack == 0 || past < .1) return;
    final fade = min(1.0, attack * 1.6), s = size.shortestSide;
    if (blocked) {
      final pulse = 1 + .12 * past;
      final center = size.center(Offset.zero) + toHero * s * .08;
      final from = toHero.direction + pi - .9;
      for (final (width, color) in [
        (.13, FightColors.moss.withValues(alpha: .45 * fade)),
        (.05, FightColors.text.withValues(alpha: fade)),
      ]) {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: s * .42 * pulse),
          from,
          1.8,
          false,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = s * width,
        );
      }
      return;
    }
    // Drei Kratzer, die schnell nach unten gezogen werden.
    final drawn = min(1.0, (past - .1) / .2);
    for (final i in [-1, 0, 1]) {
      final start = Offset(size.width / 2 + (i * .22 + .16) * s, s * .14);
      final end = start + Offset(-.3 * s, size.height - s * .28);
      final tip = Offset.lerp(start, end, drawn)!;
      final along = (tip - start) / 2, middle = start + along;
      final thick = Offset(-along.dy, along.dx) / along.distance * s * .035;
      canvas.drawPath(
        Path()
          ..moveTo(start.dx, start.dy)
          ..quadraticBezierTo(
            middle.dx + thick.dx * 2,
            middle.dy + thick.dy * 2,
            tip.dx,
            tip.dy,
          )
          ..quadraticBezierTo(
            middle.dx - thick.dx * 2,
            middle.dy - thick.dy * 2,
            start.dx,
            start.dy,
          ),
        Paint()..color = FightColors.blood.withValues(alpha: fade),
      );
    }
  }

  @override
  bool shouldRepaint(StrikePainter old) =>
      old.attack != attack || old.blocked != blocked;
}

/// Zacken hinter dem Gegner, größer bei mehr Wucht.
class _ImpactPainter extends CustomPainter {
  const _ImpactPainter({required this.hurt, required this.power});

  final double hurt, power;

  @override
  void paint(Canvas canvas, Size size) {
    final reach = size.shortestSide * (.42 + .2 * power) * (1.25 - .35 * hurt);
    final count = 8 + (power * 6).round();
    final path = Path();
    for (var i = 0; i < count * 2; i++) {
      final angle = pi * i / count;
      final r = i.isEven ? reach : reach * .55;
      final o = Offset(cos(angle), sin(angle)) * r;
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas
      ..save()
      ..translate(size.width / 2, size.height * .55)
      ..drawPath(
        path..close(),
        Paint()
          ..color = Color.lerp(
            FightColors.text,
            FightColors.gold,
            power,
          )!.withValues(alpha: min(1, hurt * 1.8)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ImpactPainter old) =>
      old.hurt != hurt || old.power != power;
}

/// Heller Rand, fahler Schein und etwas Glut von unten, damit schwarze Konturen und dunkle Kleidung
/// auf dem dunklen Grund nicht untergehen.
class _RimLight extends StatelessWidget {
  const _RimLight(this.figure);

  final Widget figure;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _HaloPainter(),
    child: Stack(
      children: [
        ExcludeSemantics(
          child: ImageFiltered(
            imageFilter: ImageFilter.dilate(radiusX: 1.6, radiusY: 1.6),
            child: ColorFiltered(
              colorFilter: const ColorFilter.mode(
                Color(0xFFE6E8EE),
                BlendMode.srcIn,
              ),
              child: figure,
            ),
          ),
        ),
        figure,
      ],
    ),
  );
}

/// Drückt einen runden Verlauf flach, passend zum Schein am Boden.
class _Flat extends GradientTransform {
  const _Flat();

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final c = bounds.center;
    return Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..scaleByDouble(bounds.width / bounds.height, 1, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
  }
}

class _HaloPainter extends CustomPainter {
  const _HaloPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final area = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide * .62,
    );
    canvas.drawOval(
      area,
      Paint()
        ..shader = const RadialGradient(
          stops: [.2, 1],
          colors: [Color(0x66A9B0BF), Color(0x00A9B0BF)],
        ).createShader(area),
    );
    final feet = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * .9),
      width: size.width * 1.05,
      height: size.height * .5,
    );
    canvas.drawOval(
      feet,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x8CFF7A3C), Color(0x00FF7A3C)],
          transform: _Flat(),
        ).createShader(feet),
    );
  }

  @override
  bool shouldRepaint(_HaloPainter old) => false;
}
