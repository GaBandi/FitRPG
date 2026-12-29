import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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

/// Ein Gegner: sein Bild aus `assets/enemies/`, sonst eine Zeichnung.
///
/// [hurt] und [attack] laufen nach einem Ereignis von 1 auf 0 zurück.
class EnemyArt extends ConsumerWidget {
  const EnemyArt(
    this.id, {
    super.key,
    this.hurt = 0,
    this.attack = 0,
    this.beaten = false,
  });

  final String id;
  final double hurt, attack;
  final bool beaten;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final images = ref.watch(enemyImagesProvider).value ?? const {};
    final fallen = beaten ? images['${id}_besiegt'] : null;
    final path = fallen ?? images[id];
    if (path == null) {
      return _RimLight(
        CustomPaint(
          size: Size.infinite,
          painter: id == 'moosling'
              ? MooslingPainter(hurt: hurt, attack: attack, beaten: beaten)
              : _StandInPainter(id, hurt: hurt, attack: attack, beaten: beaten),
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
    if (beaten && fallen == null) {
      image = ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          .3, .5, .1, 0, 0, //
          .3, .5, .1, 0, 0,
          .3, .5, .1, 0, 0,
          0, 0, 0, 1, 0,
        ]),
        child: Transform.rotate(angle: .35, child: image),
      );
    }
    return Center(
      child: Transform.translate(
        offset: Offset(sin(hurt * pi * 5) * 8 * hurt, 0),
        child: Transform.scale(
          alignment: Alignment.bottomCenter,
          scaleX: 1 + .1 * hurt + .16 * attack,
          scaleY: 1 - .1 * hurt + .16 * attack,
          child: _RimLight(image),
        ),
      ),
    );
  }
}

/// Heller Rand und fahler Schein, damit schwarze Konturen und dunkle Kleidung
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
                Color(0xFFE4DCEF),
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

class _HaloPainter extends CustomPainter {
  const _HaloPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide * .62,
    );
    canvas.drawOval(
      area,
      Paint()
        ..shader = const RadialGradient(
          stops: [.2, 1],
          colors: [Color(0x8C9A8FB8), Color(0x009A8FB8)],
        ).createShader(area),
    );
  }

  @override
  bool shouldRepaint(_HaloPainter old) => false;
}

/// Einfacher Muskelprotz, bis es ein Bild gibt. Farbe und Kopfschmuck
/// unterscheiden die Gegner.
class _StandInPainter extends CustomPainter {
  const _StandInPainter(
    this.id, {
    required this.hurt,
    required this.attack,
    required this.beaten,
  });

  final String id;
  final double hurt, attack;
  final bool beaten;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas
      ..save()
      ..translate(size.width / 2, size.height - s * .04)
      ..scale(
        s * (1 + .1 * hurt + .14 * attack),
        s * (1 - .12 * hurt + .14 * attack) * (beaten ? .7 : 1),
      )
      ..translate(sin(hurt * pi * 5) * .05 * hurt, 0);

    const ink = Color(0xFF1B1B2F);
    final base = switch (id) {
      'dornwolf' => const Color(0xFF7D8597),
      'knochenwaechter' => const Color(0xFFF1E9D2),
      'steintroll' => const Color(0xFF6C9A8B),
      _ => const Color(0xFF8E5BD0),
    };
    final outline = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = .025;
    void shape(Path path, Color color) => canvas
      ..drawPath(
        path,
        Paint()..color = Color.lerp(color, Colors.white, hurt * .55)!,
      )
      ..drawPath(path, outline);
    Path oval(double x, double y, double w, double h) =>
        Path()
          ..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h));
    Path poly(List<Offset> points) => Path()..addPolygon(points, true);

    canvas.drawOval(
      const Rect.fromLTRB(-.4, -.04, .4, .04),
      Paint()..color = const Color(0x55000000),
    );
    for (final side in [-1.0, 1.0]) {
      shape(oval(side * .11, -.09, .13, .19), base);
    }
    // Hose, dann ein viel zu breiter Oberkörper
    shape(
      poly(const [
        Offset(-.19, -.26),
        Offset(.19, -.26),
        Offset(.15, -.13),
        Offset(-.15, -.13),
      ]),
      const Color(0xFFE63946),
    );
    shape(
      poly(const [
        Offset(-.33, -.6),
        Offset(.33, -.6),
        Offset(.17, -.24),
        Offset(-.17, -.24),
      ]),
      base,
    );
    canvas
      ..drawLine(const Offset(0, -.55), const Offset(0, -.3), outline)
      ..drawLine(const Offset(-.17, -.45), const Offset(.17, -.45), outline)
      ..drawLine(const Offset(-.1, -.36), const Offset(.1, -.36), outline);
    for (final side in [-1.0, 1.0]) {
      shape(oval(side * .37, -.52, .19, .23), base);
      shape(oval(side * .42, -.66 - attack * .08, .15, .17), base);
    }

    // Kopfschmuck hinter dem Gesicht
    switch (id) {
      case 'dornwolf':
        for (final side in [-1.0, 1.0]) {
          shape(
            poly([
              Offset(side * .16, -.76),
              Offset(side * .17, -.97),
              Offset(side * .03, -.85),
            ]),
            base,
          );
        }
      case 'steintroll':
        for (final side in [-1.0, 1.0]) {
          shape(oval(side * .19, -.75, .12, .1), base);
        }
      case 'hohlkoenig':
        shape(
          poly(const [
            Offset(-.15, -.82),
            Offset(-.17, -.98),
            Offset(-.07, -.91),
            Offset(0, -1),
            Offset(.07, -.91),
            Offset(.17, -.98),
            Offset(.15, -.82),
          ]),
          const Color(0xFFFFD23F),
        );
    }
    shape(oval(0, -.73, .32, .28), base);
    for (final side in [-1.0, 1.0]) {
      final eye = Offset(side * .07, -.75);
      if (beaten) {
        canvas
          ..drawLine(
            eye.translate(-.03, -.03),
            eye.translate(.03, .03),
            outline,
          )
          ..drawLine(
            eye.translate(.03, -.03),
            eye.translate(-.03, .03),
            outline,
          );
        continue;
      }
      canvas
        ..drawCircle(eye, .04, Paint()..color = Colors.white)
        ..drawCircle(eye.translate(0, .005), .02, Paint()..color = ink)
        ..drawLine(
          eye.translate(side * .05, -.06),
          eye.translate(-side * .035, -.03),
          outline,
        );
    }
    canvas
      ..drawArc(
        Rect.fromCenter(
          center: const Offset(0, -.63),
          width: .13,
          height: .05 + .06 * attack,
        ),
        pi,
        pi,
        attack > 0,
        attack > 0 ? (Paint()..color = ink) : outline,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_StandInPainter old) =>
      old.id != id ||
      old.hurt != hurt ||
      old.attack != attack ||
      old.beaten != beaten;
}
