import 'dart:math';

import 'package:fitness_world/fitness_world.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';

/// Lage eines Orts auf einer Karte der Größe [size].
Offset mapPoint(Json place, Size size) {
  final at = (place['map'] as List).cast<int>();
  return Offset(
    size.width * (.06 + .86 * at[0] / 100),
    size.height * (.04 + .84 * at[1] / 100),
  );
}

/// Der gewundene Weg zwischen zwei Orten.
Path routePath(Journey journey, Json route, Size size) {
  final a = mapPoint(journey.placeData(route['from'] as String), size);
  final b = mapPoint(journey.placeData(route['to'] as String), size);
  final d = b - a;
  final side = Offset(-d.dy, d.dx) * .16;
  return Path()
    ..moveTo(a.dx, a.dy)
    ..cubicTo(
      a.dx + d.dx / 3 + side.dx,
      a.dy + d.dy / 3 + side.dy,
      a.dx + d.dx * 2 / 3 - side.dx,
      a.dy + d.dy * 2 / 3 - side.dy,
      b.dx,
      b.dy,
    );
}

/// Landschaft und Wege. Die Orte selbst liegen als Schaltflächen darüber.
class MapPainter extends CustomPainter {
  const MapPainter(this.journey);

  final Journey journey;

  static Paint _ink(double width) => Paint()
    ..color = ComicColors.ink
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..strokeWidth = width;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = const Color(0xFF2E3B2C));

    // Verschneites Hochland oben, Sumpf unten
    void land(Path path, Color color) => canvas
      ..drawPath(path, Paint()..color = color)
      ..drawPath(path, _ink(2));
    land(
      Path()
        ..moveTo(-9, -9)
        ..lineTo(w + 9, -9)
        ..lineTo(w + 9, h * .4)
        ..quadraticBezierTo(w * .8, h * .3, w * .62, h * .42)
        ..quadraticBezierTo(w * .4, h * .3, w * .3, h * .22)
        ..quadraticBezierTo(w * .15, h * .2, -9, h * .1)
        ..close(),
      const Color(0xFF4B4C63),
    );
    land(
      Path()..addOval(
        Rect.fromCenter(
          center: Offset(w * .43, h * .82),
          width: w * .36,
          height: h * .15,
        ),
      ),
      const Color(0xFF1F3A38),
    );

    // Rasterpunkte wie im gedruckten Comic
    final dot = Paint()..color = Colors.white.withValues(alpha: .07);
    for (var y = 0.0, row = 0; y < h; y += 9, row++) {
      for (var x = row.isEven ? 0.0 : 5.0; x < w; x += 10) {
        canvas.drawCircle(Offset(x, y), 1.8 * (1 - y / h), dot);
      }
    }

    final river = Path()
      ..moveTo(w * .02, h * .3)
      ..cubicTo(w * .4, h * .38, w * .5, h * .55, w * .74, h * .56)
      ..quadraticBezierTo(w * .9, h * .58, w * 1.05, h * .5);
    canvas
      ..drawPath(river, _ink(17))
      ..drawPath(river, _ink(12)..color = const Color(0xFF2F5F80));

    for (final (x, y, s) in [
      (.4, .1, 1.1), (.55, .16, .8), (.25, .1, .7), (.66, .08, .9), //
      (.45, .24, .7), (.95, .25, .8), (.34, .17, .8),
    ]) {
      _mountain(canvas, Offset(w * x, h * y), w * .09 * s);
    }
    for (final (x, y) in [
      (.08, .55), (.13, .5), (.1, .63), (.36, .6), (.4, .68), (.07, .72), //
      (.62, .75), (.68, .8), (.9, .78), (.95, .7), (.85, .85), (.1, .4),
      (.35, .43), (.57, .68),
    ]) {
      _tree(canvas, Offset(w * x, h * y), w * .025);
    }

    for (final (x, y) in [(.52, .86), (.28, .5), (.78, .9), (.22, .8)]) {
      _deadTree(canvas, Offset(w * x, h * y), w * .05);
    }
    _gloom(canvas, size);
    _routes(canvas, size);

    canvas.drawRect(Offset.zero & size, _ink(5));
  }

  void _mountain(Canvas canvas, Offset at, double r) {
    final body = Path()
      ..moveTo(at.dx - r, at.dy + r * .8)
      ..lineTo(at.dx, at.dy - r * .8)
      ..lineTo(at.dx + r, at.dy + r * .8)
      ..close();
    final snow = Path()
      ..moveTo(at.dx, at.dy - r * .8)
      ..lineTo(at.dx + r * .4, at.dy - r * .15)
      ..lineTo(at.dx + r * .1, at.dy - r * .3)
      ..lineTo(at.dx - r * .1, at.dy - r * .05)
      ..lineTo(at.dx - r * .4, at.dy - r * .15)
      ..close();
    canvas
      ..drawPath(body, Paint()..color = const Color(0xFF2F3044))
      ..drawPath(snow, Paint()..color = const Color(0xFFA6A9C0))
      ..drawPath(body, _ink(2.5));
  }

  void _tree(Canvas canvas, Offset at, double r) {
    canvas.drawLine(at, at.translate(0, r * 1.7), _ink(4));
    for (final paint in [Paint()..color = const Color(0xFF1D3A2B), _ink(2.5)]) {
      canvas.drawCircle(at, r, paint);
    }
    canvas.drawCircle(
      at.translate(-r * .3, -r * .3),
      r * .3,
      Paint()..color = const Color(0xFF3B6248),
    );
  }

  void _deadTree(Canvas canvas, Offset at, double r) {
    final wood = Path()
      ..moveTo(at.dx, at.dy + r)
      ..lineTo(at.dx, at.dy - r * .2)
      ..lineTo(at.dx - r * .5, at.dy - r * .9)
      ..moveTo(at.dx, at.dy + r * .1)
      ..lineTo(at.dx + r * .6, at.dy - r * .5)
      ..lineTo(at.dx + r * .55, at.dy - r)
      ..moveTo(at.dx, at.dy - r * .2)
      ..lineTo(at.dx + r * .15, at.dy - r * .95);
    canvas.drawPath(wood, _ink(3));
  }

  /// Nebelbänke und ein dunkler Rand. Liegt unter den Wegen, damit die gut
  /// sichtbar bleiben.
  void _gloom(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final mist = Paint()
      ..color = const Color(0x2EC3BCD6)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .035);
    for (final (x, y, wide) in [
      (.2, .3, .7), (.8, .4, .6), (.4, .84, .8), (.95, .88, .5), //
    ]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * x, h * y),
          width: w * wide,
          height: h * .06,
        ),
        mist,
      );
    }
    final area = Offset.zero & size;
    canvas.drawRect(
      area,
      Paint()
        ..shader = const RadialGradient(
          radius: .85,
          stops: [.45, 1],
          colors: [Color(0x00070609), Color(0xC0070609)],
        ).createShader(area),
    );
  }

  void _routes(Canvas canvas, Size size) {
    for (final route in journey.routes) {
      final known =
          journey.visited.contains(route['from']) ||
          journey.visited.contains(route['to']);
      if (!known) continue;
      final id = route['id'];
      final metric = routePath(journey, route, size).computeMetrics().first;
      final walked = journey.walked.contains(id);
      for (final (width, color) in [
        (9.0, ComicColors.ink),
        (5.0, walked ? ComicColors.yellow : const Color(0xFFBDB4C8)),
      ]) {
        for (var d = 0.0; d < metric.length; d += 16) {
          canvas.drawPath(
            metric.extractPath(d, min(d + (walked ? 16 : 8), metric.length)),
            _ink(width)..color = color,
          );
        }
      }
      if (journey.trip case final trip? when trip.route == id) {
        final at = metric.length * trip.at / (route['steps'] as int);
        canvas.drawPath(
          trip.forward
              ? metric.extractPath(0, at)
              : metric.extractPath(at, metric.length),
          _ink(6)..color = ComicColors.red,
        );
      }
    }
  }

  @override
  bool shouldRepaint(MapPainter old) => old.journey != journey;
}

/// Wo der Held gerade steht.
Offset heroPoint(Journey journey, Size size) {
  final trip = journey.trip;
  if (trip == null) return mapPoint(journey.placeData(journey.place), size);
  final route = journey.routeData(trip.route);
  final metric = routePath(journey, route, size).computeMetrics().first;
  return metric
      .getTangentForOffset(metric.length * trip.at / (route['steps'] as int))!
      .position;
}
