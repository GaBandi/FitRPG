import 'dart:math';

import 'package:flutter/widgets.dart';

import '../motion/exercise.dart';
import '../motion/pose.dart';
import 'fight_colors.dart';

const _bones = [
  (Joint.shoulderL, Joint.shoulderR), (Joint.hipL, Joint.hipR), //
  (Joint.shoulderL, Joint.hipL), (Joint.shoulderR, Joint.hipR),
  (Joint.shoulderL, Joint.elbowL), (Joint.elbowL, Joint.wristL),
  (Joint.shoulderR, Joint.elbowR), (Joint.elbowR, Joint.wristR),
  (Joint.hipL, Joint.kneeL), (Joint.kneeL, Joint.ankleL),
  (Joint.hipR, Joint.kneeR), (Joint.kneeR, Joint.ankleR),
];

/// Das Skelett über dem Kamerabild. Es leuchtet golden, sobald die volle Tiefe
/// erreicht ist.
class SkeletonPainter extends CustomPainter {
  SkeletonPainter({required this.pose, required this.depth});

  final Pose? pose;
  final double depth;

  @override
  void paint(Canvas canvas, Size size) {
    final pose = this.pose;
    if (pose == null) return;
    Offset at(int i) =>
        Offset(pose.image[i].x * size.width, pose.image[i].y * size.height);
    final width = max(4.0, size.shortestSide * 0.016);
    final color = Color.lerp(
      FightColors.text,
      depth >= 1 ? FightColors.gold : FightColors.ember,
      depth.clamp(0.0, 1.0),
    )!;
    for (final (a, b) in _bones) {
      final seen = min(pose.image[a].visibility, pose.image[b].visibility);
      final alpha = seen > 0.5 ? 1.0 : 0.3;
      for (final (c, w) in [(FightColors.night, 1.9), (color, 1.0)]) {
        canvas.drawLine(
          at(a),
          at(b),
          Paint()
            ..color = c.withValues(alpha: alpha)
            ..strokeWidth = width * w
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    for (final i in {
      for (final (a, b) in _bones) ...[a, b],
    }) {
      final alpha = pose.image[i].visibility > 0.5 ? 1.0 : 0.3;
      canvas
        ..drawCircle(
          at(i),
          width * 1.3,
          Paint()..color = FightColors.night.withValues(alpha: alpha),
        )
        ..drawCircle(
          at(i),
          width * 0.8,
          Paint()..color = FightColors.text.withValues(alpha: alpha),
        );
    }
  }

  @override
  bool shouldRepaint(SkeletonPainter old) => true;
}

/// Umriss als Aufstellhilfe: Hier soll der Körper hin.
class OutlinePainter extends CustomPainter {
  const OutlinePainter({required this.good});

  final bool good;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height * 0.68, x = size.width / 2;
    final top = size.height * 0.24;
    Offset p(double dx, double dy) => Offset(x + dx * h, top + dy * h);
    final body = Path()
      ..moveTo(p(-.05, .17).dx, p(0, .17).dy)
      ..quadraticBezierTo(
        p(-.14, .18).dx,
        p(0, .18).dy,
        p(-.145, .25).dx,
        p(0, .25).dy,
      )
      ..lineTo(p(-.165, .5).dx, p(0, .5).dy)
      ..lineTo(p(-.115, .5).dx, p(0, .5).dy)
      ..lineTo(p(-.095, .32).dx, p(0, .32).dy)
      ..lineTo(p(-.1, .52).dx, p(0, .52).dy)
      ..lineTo(p(-.11, 1).dx, p(0, 1).dy)
      ..lineTo(p(-.035, 1).dx, p(0, 1).dy)
      ..lineTo(p(0, .58).dx, p(0, .58).dy)
      ..lineTo(p(.035, 1).dx, p(0, 1).dy)
      ..lineTo(p(.11, 1).dx, p(0, 1).dy)
      ..lineTo(p(.1, .52).dx, p(0, .52).dy)
      ..lineTo(p(.095, .32).dx, p(0, .32).dy)
      ..lineTo(p(.115, .5).dx, p(0, .5).dy)
      ..lineTo(p(.165, .5).dx, p(0, .5).dy)
      ..lineTo(p(.145, .25).dx, p(0, .25).dy)
      ..quadraticBezierTo(
        p(.14, .18).dx,
        p(0, .18).dy,
        p(.05, .17).dx,
        p(0, .17).dy,
      )
      ..close();
    final head = Path()
      ..addOval(Rect.fromCircle(center: p(0, .075), radius: .07 * h));
    final color = good ? FightColors.moss : FightColors.text;
    for (final path in [head, body]) {
      canvas
        ..drawPath(path, Paint()..color = color.withValues(alpha: .1))
        ..drawPath(
          path,
          Paint()
            ..color = color.withValues(alpha: .85)
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = 4,
        );
    }
  }

  @override
  bool shouldRepaint(OutlinePainter old) => old.good != good;
}

/// Aufstellhilfe für Liegestütze: eine Figur in der Stützposition.
class PlankPainter extends CustomPainter {
  const PlankPainter({required this.good});

  final bool good;

  @override
  void paint(Canvas canvas, Size size) {
    // Die Figur ist rund 1,6 Meter lang und 0,8 Meter hoch.
    final m = min(size.width / 1.9, size.height / 1.1);
    Offset p(double x, double y) =>
        Offset(size.width / 2 + (x + .57) * m, size.height * .88 + y * m);
    final color = good ? FightColors.moss : FightColors.text;
    // Eine Ebene, damit sich überlappende Teile nicht aufhellen.
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = const Color(0x73000000),
    );
    void limb(List<Offset> points, double width) => canvas.drawPath(
      Path()..addPolygon(points, false),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = width * m,
    );
    limb([p(-.48, -.36), p(-1.26, -.08), p(-1.28, 0)], .12);
    limb([p(0, -.5), p(-.48, -.36)], .2);
    limb([p(.02, -.52), p(-.02, -.26), p(0, 0)], .09);
    canvas
      ..drawCircle(p(.24, -.6), .11 * m, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(PlankPainter old) => old.good != good;
}

/// Dauer einer idealen Wiederholung in der Zielkurve.
const targetRepMs = 5000.0;

/// Zieltiefe [ms] nach Beginn der Wiederholung.
double targetDepth(double ms, [double length = targetRepMs]) =>
    ms < 0 || ms > length ? 0 : (1 - cos(2 * pi * ms / length)) / 2;

typedef TracePoint = ({double ms, double? depth});
typedef TraceMark = ({double ms, String label, Color color});

/// Zielkurve wie bei Guitar Hero: Die breite Bahn ist das Ziel, die Linie bist
/// du. Unten ist tief.
class TrackPainter extends CustomPainter {
  TrackPainter({
    required this.nowMs,
    required this.trace,
    required this.marks,
    required this.repStartMs,
    required this.exercise,
    required this.showTarget,
    this.repMs = targetRepMs,
  });

  static const _windowMs = 8000.0;

  final double nowMs;
  final List<TracePoint> trace;
  final List<TraceMark> marks;
  final double? repStartMs;
  final Exercise exercise;
  final bool showTarget;

  /// So lange soll die Wiederholung dauern.
  final double repMs;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final nowX = size.width * 0.5;
    double x(double ms) => nowX + (ms - nowMs) * size.width / _windowMs;
    const top = 34.0;
    final bottom = size.height - 26;
    double y(double depth) => top + depth.clamp(-0.08, 1.12) * (bottom - top);

    canvas.drawRect(
      Rect.fromLTRB(0, y(exercise.minDepth), size.width, y(1)),
      Paint()..color = FightColors.gold.withValues(alpha: .12),
    );
    canvas.drawLine(
      Offset(0, y(1)),
      Offset(size.width, y(1)),
      Paint()
        ..color = FightColors.gold
        ..strokeWidth = 2,
    );
    _label(
      canvas,
      'Volle Tiefe',
      Offset(12, y(1) + 4),
      const TextStyle(
        color: FightColors.gold,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );

    if (showTarget) {
      // Ohne laufende Wiederholung wartet die Bahn rechts von der Jetzt-Linie.
      final from = repStartMs ?? nowMs + 250;
      final path = Path()..moveTo(x(from), y(0));
      for (var ms = 0.0; ms <= repMs; ms += 80) {
        path.lineTo(x(from + ms), y(targetDepth(ms, repMs)));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = FightColors.text.withValues(alpha: .28)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 22,
      );
    }

    final line = Path();
    var pen = false;
    for (final point in trace) {
      final depth = point.depth;
      if (depth == null) {
        pen = false;
        continue;
      }
      final o = Offset(x(point.ms), y(depth));
      pen ? line.lineTo(o.dx, o.dy) : line.moveTo(o.dx, o.dy);
      pen = true;
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = FightColors.ember
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 6,
    );

    for (final mark in marks) {
      _label(
        canvas,
        mark.label,
        Offset(x(mark.ms), 4),
        TextStyle(color: mark.color, fontSize: 20, fontWeight: FontWeight.w800),
        centered: true,
      );
    }

    canvas.drawRect(
      Rect.fromLTWH(nowX - 1.5, 28, 3, size.height),
      Paint()..color = FightColors.text,
    );
    if (trace.lastOrNull?.depth case final depth?) {
      canvas.drawCircle(
        Offset(nowX, y(depth)),
        12,
        Paint()..color = FightColors.text,
      );
    }
  }

  static void _label(
    Canvas canvas,
    String text,
    Offset at,
    TextStyle style, {
    bool centered = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(canvas, centered ? at.translate(-painter.width / 2, 0) : at)
      ..dispose();
  }

  @override
  bool shouldRepaint(TrackPainter old) => true;
}

/// Dieselben Angaben wie [TrackPainter] als große Säule für das Querformat, die
/// man auch vom Boden aus erkennt: oben die Startposition, unten volle Tiefe.
/// Der Ball bist du, der Ring gibt das Tempo vor.
class DepthGaugePainter extends CustomPainter {
  const DepthGaugePainter(this.track);

  final TrackPainter track;

  /// Was gerade zu tun ist, null ohne laufende Runde.
  static String? command(TrackPainter track) {
    if (!track.showTarget) return null;
    final start = track.repStartMs;
    if (start == null) return 'Runter';
    // Hoch geht es nach voller Tiefe, beim Umkehren und nach der halben Zeit.
    final deepest = track.trace
        .where((p) => p.ms >= start)
        .fold(0.0, (most, p) => max(most, p.depth ?? 0));
    final up =
        deepest >= 1 ||
        track.nowMs - start > track.repMs / 2 ||
        (track.trace.lastOrNull?.depth ?? deepest) < deepest - .15;
    return up ? 'Hoch!' : 'Runter';
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final word = command(track);
    final depth = track.trace.lastOrNull?.depth;
    final full = (depth ?? 0) >= 1;
    final ball = size.width * .13, middle = size.width / 2;
    final top = 62 + ball, bottom = size.height - ball - 12;
    double y(double depth) => top + depth.clamp(-.08, 1.08) * (bottom - top);

    if (word != null) {
      final up = word == 'Hoch!';
      TrackPainter._label(
        canvas,
        word,
        Offset(middle, 4),
        TextStyle(
          color: up ? FightColors.gold : FightColors.text,
          fontSize: size.width * .2,
          height: 1.1,
          fontWeight: FontWeight.w900,
        ),
        centered: true,
      );
    }
    // Trefferzone bis zum unteren Rand, damit das Ziel groß genug ist.
    canvas
      ..drawRect(
        Rect.fromLTRB(0, y(track.exercise.minDepth), size.width, size.height),
        Paint()..color = FightColors.gold.withValues(alpha: full ? .75 : .28),
      )
      ..drawRect(
        Rect.fromLTRB(0, y(1) - 4, size.width, y(1) + 4),
        Paint()..color = FightColors.gold,
      );
    final column = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = ball * 1.3;
    canvas.drawLine(
      Offset(middle, y(0)),
      Offset(middle, y(1)),
      column..color = FightColors.night.withValues(alpha: .7),
    );
    if (depth != null) {
      canvas.drawLine(
        Offset(middle, y(0)),
        Offset(middle, y(depth)),
        column..color = full ? FightColors.gold : FightColors.ember,
      );
    }
    if (track.showTarget) {
      final start = track.repStartMs;
      final goal = start == null
          ? 0.0
          : targetDepth(track.nowMs - start, track.repMs);
      canvas.drawCircle(
        Offset(middle, y(goal)),
        ball * 1.45,
        Paint()
          ..color = FightColors.text
          ..style = PaintingStyle.stroke
          ..strokeWidth = ball * .28,
      );
    }
    if (depth != null) {
      canvas
        ..drawCircle(
          Offset(middle, y(depth)),
          ball * 1.08,
          Paint()..color = FightColors.night,
        )
        ..drawCircle(
          Offset(middle, y(depth)),
          ball * .95,
          Paint()..color = FightColors.text,
        );
    }
  }

  @override
  bool shouldRepaint(DepthGaugePainter old) => true;
}

/// Der Moosling: ein beleidigter Mooshügel mit Augen.
///
/// [hurt] und [attack] laufen nach einem Ereignis von 1 auf 0 zurück.
class MooslingPainter extends CustomPainter {
  const MooslingPainter({this.hurt = 0, this.attack = 0, this.beaten = false});

  final double hurt;
  final double attack;
  final bool beaten;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas
      ..save()
      ..translate(size.width / 2, size.height - s * .06)
      ..scale(
        s * (1 + .12 * hurt + .16 * attack),
        s * (1 - .16 * hurt + .16 * attack) * (beaten ? .62 : 1),
      )
      ..translate(sin(hurt * pi * 5) * .05 * hurt, 0);

    Paint fill(Color c) =>
        Paint()..color = Color.lerp(c, const Color(0xFFFFFFFF), hurt * .55)!;
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w;
    const dark = Color(0xFF1C3320);

    canvas.drawOval(
      const Rect.fromLTRB(-.44, -.05, .44, .05),
      Paint()..color = const Color(0x66000000),
    );
    // Steinfüße
    for (final x in [-.2, .2]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, -.04), width: .24, height: .13),
        fill(const Color(0xFF6D7468)),
      );
    }
    // Körper mit zotteligem Rand
    final body = Path()..moveTo(-.42, -.08);
    const tufts = 13;
    for (var i = 0; i <= tufts; i++) {
      final a = pi - pi * i / tufts, b = a - pi / tufts / 2;
      Offset o(double angle, double r) =>
          Offset(cos(angle) * .42 * r, -.1 - sin(angle) * .62 * r);
      if (i > 0) body.lineTo(o(a, 1).dx, o(a, 1).dy);
      if (i < tufts) body.lineTo(o(b, 1.09).dx, o(b, 1.09).dy);
    }
    body
      ..lineTo(.42, -.08)
      ..quadraticBezierTo(0, .02, -.42, -.08)
      ..close();
    canvas
      ..drawPath(body, fill(const Color(0xFF5E9A45)))
      ..save()
      ..clipPath(body)
      ..drawOval(
        const Rect.fromLTRB(-.5, -.34, .5, .2),
        fill(const Color(0xFF467A38)),
      )
      ..drawOval(
        const Rect.fromLTRB(-.3, -.74, .12, -.5),
        fill(const Color(0xFF86C062)),
      )
      ..restore();
    // Pilze auf dem Kopf
    for (final (x, y, r) in [(.17, -.68, .085), (.29, -.57, .055)]) {
      canvas
        ..drawLine(
          Offset(x, y + r * 1.4),
          Offset(x, y),
          stroke(const Color(0xFFE9DFC4), r * .7),
        )
        ..drawArc(
          Rect.fromCircle(center: Offset(x, y), radius: r),
          pi,
          pi,
          true,
          fill(const Color(0xFFD8583F)),
        )
        ..drawCircle(
          Offset(x - r * .35, y - r * .45),
          r * .17,
          fill(const Color(0xFFF6EBD2)),
        );
    }
    // Augen, Brauen, Mund
    for (final side in [-1.0, 1.0]) {
      final eye = Offset(side * .14, -.4);
      if (beaten) {
        canvas
          ..drawLine(
            eye.translate(-.05, -.05),
            eye.translate(.05, .05),
            stroke(dark, .03),
          )
          ..drawLine(
            eye.translate(.05, -.05),
            eye.translate(-.05, .05),
            stroke(dark, .03),
          );
        continue;
      }
      canvas
        ..drawCircle(eye, .085, fill(const Color(0xFFFFF3C9)))
        ..drawCircle(
          eye.translate(-side * .015, .015),
          .038,
          Paint()..color = dark,
        )
        ..drawLine(
          eye.translate(side * .1, -.12),
          eye.translate(-side * .07, -.06 + attack * .02),
          stroke(dark, .035),
        );
    }
    final open = .02 + .1 * attack;
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: const Offset(0, -.24),
          width: .2,
          height: open * 2,
        ),
        Paint()..color = dark,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(MooslingPainter old) =>
      old.hurt != hurt || old.attack != attack || old.beaten != beaten;
}
