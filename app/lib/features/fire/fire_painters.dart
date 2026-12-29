import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';

const _flameRed = Color(0xFFC2402B);
const _flameOrange = ComicColors.ember;
const _flameCore = Color(0xFFFFE2A0);
const _wood = Color(0xFF6A4630);
const _stone = Color(0xFF6B707C);
const _ash = Color(0xFF3A3E48);

/// Das Feuer im Gym. [stage] geht von 0 (Funke) bis 3 (Leuchtfeuer), ohne
/// Stufe liegt nur kalte Asche da.
class FirePainter extends CustomPainter {
  const FirePainter(this.stage, {this.frozen = false});

  final int? stage;

  /// In der Pause brennt es ruhig in Blau weiter.
  final bool frozen;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas
      ..save()
      ..translate((size.width - s) / 2, (size.height - s) / 2)
      ..scale(s / 100);
    final level = stage;
    final height = switch (level) {
      null => 0.0,
      0 => 24.0,
      1 => 44.0,
      2 => 60.0,
      _ => 76.0,
    };
    final ground = level == null ? 82.0 : 84.0;
    if (level != null) {
      final glow = Offset(50, ground - height * .45);
      canvas.drawCircle(
        glow,
        height * .5 + 14,
        Paint()
          ..shader =
              RadialGradient(
                colors: [
                  (frozen ? ComicColors.blue : _flameOrange).withValues(
                    alpha: .5,
                  ),
                  (frozen ? ComicColors.blue : _flameOrange).withValues(
                    alpha: 0,
                  ),
                ],
              ).createShader(
                Rect.fromCircle(center: glow, radius: height * .5 + 14),
              ),
      );
    }
    if (level != null) _flames(canvas, ground, height, level);
    _logs(canvas, level);
    canvas.restore();
  }

  void _flames(Canvas canvas, double ground, double h, int level) {
    final outer = frozen ? const Color(0xFF365A94) : _flameRed;
    final middle = frozen ? ComicColors.blue : _flameOrange;
    final core = frozen ? const Color(0xFFD5E5FA) : _flameCore;
    if (level >= 2) {
      for (final side in [-1.0, 1.0]) {
        _shape(canvas, flame(50 + side * h * .27, ground, h * .58), outer);
        _fill(canvas, flame(50 + side * h * .27, ground, h * .36), middle);
      }
    }
    _shape(canvas, flame(50, ground, h), outer);
    _fill(canvas, flame(50, ground, h * .7), middle);
    _fill(canvas, flame(50, ground, h * .4), core);
    if (level >= 1) {
      for (final (x, y, r) in [
        (-.42, .8, 1.8),
        (.4, .92, 1.4),
        (.5, .6, 1.8),
      ]) {
        canvas.drawCircle(
          Offset(50 + x * h, ground - y * h),
          r,
          Paint()..color = middle,
        );
      }
    }
  }

  void _logs(Canvas canvas, int? level) {
    final wide = switch (level) {
      null || 0 => 22.0,
      1 => 27.0,
      _ => 34.0,
    };
    void log(Offset from, Offset to, Color color) {
      Paint line(Color c, double width) => Paint()
        ..color = c
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
      canvas
        ..drawLine(from, to, line(ComicColors.ink, 12))
        ..drawLine(from, to, line(color, 7.5));
    }

    final color = level == null ? _ash : _wood;
    log(Offset(50 - wide, 90), Offset(50 + wide * .8, 81), color);
    log(Offset(50 + wide, 90), Offset(50 - wide * .8, 81), color);
    if ((level ?? 0) >= 2) {
      for (final x in [-1.0, 1.0]) {
        _shape(
          canvas,
          Path()..addOval(
            Rect.fromCenter(
              center: Offset(50 + x * (wide + 7), 91),
              width: 13,
              height: 10,
            ),
          ),
          _stone,
        );
      }
    }
  }

  @override
  bool shouldRepaint(FirePainter old) =>
      old.stage != stage || old.frozen != frozen;
}

/// Eine Flamme mit der Spitze nach oben, unten bei [ground].
Path flame(double x, double ground, double h) {
  Offset at(double dx, double dy) => Offset(x + dx * h, ground - dy * h);
  final path = Path()..moveTo(at(0, 0).dx, at(0, 0).dy);
  void curve(Offset a, Offset b, Offset to) =>
      path.cubicTo(a.dx, a.dy, b.dx, b.dy, to.dx, to.dy);
  curve(at(-.3, 0), at(-.38, .24), at(-.27, .44));
  curve(at(-.22, .54), at(-.2, .56), at(-.19, .66));
  curve(at(-.1, .6), at(-.08, .52), at(-.07, .47));
  curve(at(.02, .62), at(-.04, .82), at(.06, 1));
  curve(at(.1, .78), at(.36, .6), at(.33, .3));
  curve(at(.31, .1), at(.18, 0), at(0, 0));
  return path..close();
}

void _fill(Canvas canvas, Path path, Color color) =>
    canvas.drawPath(path, Paint()..color = color);

void _shape(Canvas canvas, Path path, Color color) {
  canvas
    ..drawPath(
      path,
      Paint()
        ..color = ComicColors.ink
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 5,
    )
    ..drawPath(path, Paint()..color = color);
}

/// Trophäe einer Stufe: Fackel, Feuerschale oder Leuchtturm. Ohne [won] nur
/// als Schatten.
class TrophyPainter extends CustomPainter {
  const TrophyPainter(this.stage, {required this.won});

  final int stage;
  final bool won;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas
      ..save()
      ..translate((size.width - s) / 2, (size.height - s) / 2)
      ..scale(s / 100);
    Color tone(Color color) => won ? color : _ash;
    Path box(double l, double t, double r, double b) =>
        Path()..addRRect(RRect.fromLTRBR(l, t, r, b, const Radius.circular(3)));
    Path poly(List<(double, double)> points) =>
        Path()..addPolygon([for (final (x, y) in points) Offset(x, y)], true);
    void fire(double x, double ground, double h) {
      _shape(canvas, flame(x, ground, h), tone(_flameOrange));
      if (won) _fill(canvas, flame(x, ground, h * .55), _flameCore);
    }

    switch (stage) {
      case 1:
        fire(50, 46, 40);
        _shape(
          canvas,
          poly([(44, 50), (56, 50), (53, 94), (47, 94)]),
          tone(_wood),
        );
        _shape(canvas, box(38, 42, 62, 52), tone(ComicColors.yellow));
      case 2:
        fire(35, 50, 26);
        fire(65, 50, 26);
        fire(50, 50, 42);
        _shape(
          canvas,
          poly([(34, 70), (40, 70), (32, 94), (25, 94)]),
          tone(_stone),
        );
        _shape(
          canvas,
          poly([(60, 70), (66, 70), (75, 94), (68, 94)]),
          tone(_stone),
        );
        _shape(
          canvas,
          Path()
            ..moveTo(16, 48)
            ..lineTo(84, 48)
            ..cubicTo(80, 82, 20, 82, 16, 48)
            ..close(),
          tone(ComicColors.yellow),
        );
      default:
        if (won) {
          for (final side in [-1.0, 1.0]) {
            canvas.drawPath(
              poly([(50, 26), (50 + side * 48, 12), (50 + side * 48, 40)]),
              Paint()..color = _flameCore.withValues(alpha: .28),
            );
          }
        }
        _shape(
          canvas,
          poly([(39, 38), (61, 38), (68, 94), (32, 94)]),
          tone(ComicColors.text),
        );
        for (final (top, bottom) in [(50.0, 62.0), (74.0, 86.0)]) {
          double half(double y) => 11 + (y - 38) / 56 * 7;
          _fill(
            canvas,
            poly([
              (50 - half(top), top),
              (50 + half(top), top),
              (50 + half(bottom), bottom),
              (50 - half(bottom), bottom),
            ]),
            won ? _flameRed : ComicColors.line,
          );
        }
        _shape(canvas, box(40, 18, 60, 36), tone(_flameCore));
        if (won) _fill(canvas, flame(50, 35, 15), _flameOrange);
        _shape(canvas, box(34, 34, 66, 41), tone(_stone));
        _shape(canvas, poly([(36, 19), (64, 19), (50, 5)]), tone(_flameRed));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(TrophyPainter old) => old.stage != stage || old.won != won;
}

/// Ein Holzscheit. Leer ist es nur ein gestrichelter Platz.
class LogPainter extends CustomPainter {
  const LogPainter({required this.full});

  final bool full;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height, w = size.width;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, h * .2, w - 4, h * .6),
      Radius.circular(h * .3),
    );
    if (!full) {
      canvas.drawRRect(
        body,
        Paint()
          ..color = ComicColors.line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      return;
    }
    _shape(canvas, Path()..addRRect(body), _wood);
    final end = Offset(w - 2 - h * .3, h * .5);
    canvas
      ..drawCircle(end, h * .3, Paint()..color = const Color(0xFFC79A66))
      ..drawCircle(
        end,
        h * .15,
        Paint()
          ..color = _wood
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1, h * .05),
      );
  }

  @override
  bool shouldRepaint(LogPainter old) => old.full != full;
}
