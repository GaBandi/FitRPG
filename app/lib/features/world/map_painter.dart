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

/// Wege über dem Landschaftsbild `map_eschental`. Die Orte selbst liegen als
/// Schaltflächen darüber.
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
    canvas.clipRect(Offset.zero & size);
    _routes(canvas, size);
    canvas.drawRect(Offset.zero & size, _ink(5));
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
      // Feldweg mit Kontur, darauf Fußspuren oder die begangene Spur.
      final path = metric.extractPath(0, metric.length);
      canvas
        ..drawPath(path, _ink(11))
        ..drawPath(
          path,
          _ink(
            6.5,
          )..color = walked ? const Color(0xFFB98A4A) : const Color(0xFF5E5148),
        );
      final marks = _ink(2.5)
        ..color = walked ? const Color(0xFFFFDC8A) : const Color(0xFFA79BB0);
      for (var d = 4.0; d < metric.length; d += 12) {
        canvas.drawPath(
          metric.extractPath(d, min(d + 4, metric.length)),
          marks,
        );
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
