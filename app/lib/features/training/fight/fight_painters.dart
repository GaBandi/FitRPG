import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../../core/comic.dart';
import '../motion/exercise.dart';
import '../motion/pose.dart';
import 'fight_colors.dart';
import 'pacer.dart';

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

/// Aufstellhilfe am Boden: eine Figur in der Stützposition oder, für Sit-ups,
/// auf dem Rücken mit angestellten Beinen.
class PlankPainter extends CustomPainter {
  const PlankPainter({required this.good}) : lying = false;
  const PlankPainter.lying({required this.good}) : lying = true;

  final bool good;
  final bool lying;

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
    if (lying) {
      limb([p(-.6, -.1), p(-.9, -.42), p(-1.12, -.04), p(-1.26, -.04)], .12);
      limb([p(-.08, -.1), p(-.6, -.1)], .2);
      limb([p(-.1, -.14), p(-.3, -.24), p(-.16, -.3)], .09);
    } else {
      limb([p(-.48, -.36), p(-1.26, -.08), p(-1.28, 0)], .12);
      limb([p(0, -.5), p(-.48, -.36)], .2);
      limb([p(.02, -.52), p(-.02, -.26), p(0, 0)], .09);
    }
    canvas
      ..drawCircle(
        lying ? p(.16, -.12) : p(.24, -.6),
        .11 * m,
        Paint()..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(PlankPainter old) =>
      old.good != good || old.lying != lying;
}

typedef TracePoint = ({double ms, double? depth});
typedef TraceMark = ({double ms, String label, Color color});

/// Zielkurve wie bei Guitar Hero: Sie läuft von rechts auf die feste Linie zu
/// und zeigt damit vorher, wann es runter und wann es wieder hoch geht. Der
/// Ball bist du, unten ist tief. Bei [Exercise.upFirst] steht die Kurve auf dem
/// Kopf: Sie beginnt unten am Boden, und oben ist das Ziel.
///
/// [large] ist die Fassung fürs Querformat, die man auch vom Boden aus liest.
class TrackPainter extends CustomPainter {
  TrackPainter({
    required this.nowMs,
    required this.trace,
    required this.marks,
    required this.pacer,
    required this.exercise,
    this.large = false,
  });

  final double nowMs;
  final List<TracePoint> trace;
  final List<TraceMark> marks;
  final Pacer pacer;
  final Exercise exercise;
  final bool large;

  TrackPainter get enlarged => TrackPainter(
    nowMs: nowMs,
    trace: trace,
    marks: marks,
    pacer: pacer,
    exercise: exercise,
    large: true,
  );

  /// Was gerade zu tun ist, `null` ohne laufende Runde.
  static String? command(Pacer pacer, {bool upFirst = false}) =>
      switch (pacer.pace) {
        null => null,
        Pace.ready => 'Bereit',
        Pace.soonDown => upFirst ? 'Gleich hoch' : 'Gleich runter',
        Pace.down => upFirst ? 'Hoch!' : 'Runter',
        Pace.soonUp => upFirst ? 'Gleich runter' : 'Gleich hoch',
        Pace.up => upFirst ? 'Runter' : 'Hoch!',
      };

  Color get _outColor => exercise.upFirst ? FightColors.up : FightColors.down;
  Color get _backColor => exercise.upFirst ? FightColors.down : FightColors.up;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final head = large ? size.height * .24 : 40.0;
    final ball = large ? size.width * .085 : 12.0;
    final nowX = size.width * (large ? .27 : .3);
    final pxPerMs = (size.width - nowX) / (large ? 3600 : 5000);
    final top = head + ball * (large ? 1.3 : 1.8);
    final bottom = size.height - ball * 1.6;
    double x(double ms) => nowX + (ms - nowMs) * pxPerMs;
    double y(double depth) {
      final d = depth.clamp(-.08, 1.08);
      return top + (exercise.upFirst ? 1 - d : d) * (bottom - top);
    }

    final depth = trace.lastOrNull?.depth;

    canvas
      ..drawRect(
        exercise.upFirst
            ? Rect.fromLTRB(0, head, size.width, y(exercise.minDepth))
            : Rect.fromLTRB(0, y(exercise.minDepth), size.width, size.height),
        Paint()
          ..color = FightColors.text.withValues(
            alpha: (depth ?? 0) >= 1 ? .3 : .1,
          ),
      )
      ..drawLine(
        Offset(0, y(1)),
        Offset(size.width, y(1)),
        Paint()
          ..color = FightColors.text.withValues(alpha: .6)
          ..strokeWidth = 2,
      );

    if (pacer.running) {
      _target(canvas, pacer.startMs, x, y, ball);
      if (pacer.nextMs case final next?) _target(canvas, next, x, y, ball);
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
        ..color = FightColors.text
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = ball * .4,
    );
    canvas.drawRect(
      Rect.fromLTRB(nowX - 2, head, nowX + 2, size.height),
      Paint()..color = FightColors.text,
    );
    if (depth != null) {
      final at = Offset(nowX, y(depth));
      canvas
        ..drawCircle(at, ball * 1.25, Paint()..color = FightColors.night)
        ..drawCircle(at, ball, Paint()..color = FightColors.text);
    }
    for (final mark in marks) {
      _label(
        canvas,
        mark.label,
        Offset(x(mark.ms), head + 2),
        TextStyle(
          fontFamily: displayFont,
          color: mark.color,
          fontSize: 24,
          fontWeight: FontWeight.w800,
        ),
      );
    }
    _head(canvas, Size(size.width, head));
  }

  /// Eine Wiederholung: der Weg runter und der Weg hoch in eigener Farbe, an
  /// jedem Wechsel ein Pfeil in die neue Richtung.
  void _target(
    Canvas canvas,
    double start,
    double Function(double) x,
    double Function(double) y,
    double ball,
  ) {
    final length = pacer.length, half = length / 2;
    void way(double from, Color color) {
      final path = Path()
        ..moveTo(x(start + from), y(targetDepth(from, length)));
      for (var i = 1; i <= 32; i++) {
        final ms = from + half * i / 32;
        path.lineTo(x(start + ms), y(targetDepth(ms, length)));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = ball * 1.7,
      );
    }

    void arrow(double ms, double depth, double way) {
      final c = Offset(x(start + ms), y(depth)), r = ball * .55;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx - r, c.dy - r * .6 * way)
          ..lineTo(c.dx + r, c.dy - r * .6 * way)
          ..lineTo(c.dx, c.dy + r * .8 * way)
          ..close(),
        Paint()..color = FightColors.night,
      );
    }

    final out = exercise.upFirst ? -1.0 : 1.0;
    way(0, _outColor);
    way(half, _backColor);
    arrow(0, 0, out);
    arrow(half, 1, -out);
  }

  /// Die Ansage mit einem Balken, der bis zum nächsten Wechsel abläuft. In der
  /// Vorwarnung trägt sie schon die Farbe der neuen Richtung.
  void _head(Canvas canvas, Size size) {
    final word = command(pacer, upFirst: exercise.upFirst);
    if (word == null) return;
    final color = switch (pacer.pace!) {
      Pace.ready => FightColors.muted,
      Pace.soonDown || Pace.down => _outColor,
      Pace.soonUp || Pace.up => _backColor,
    };
    final now = pacer.pace == Pace.down || pacer.pace == Pace.up;
    final bar = size.height * .16;
    canvas
      ..drawRect(
        Offset.zero & size,
        Paint()..color = now ? color : FightColors.night,
      )
      ..drawRect(
        Rect.fromLTWH(0, size.height - bar, size.width * pacer.left, bar),
        Paint()..color = now ? FightColors.text : color,
      );
    var fontSize = (size.height - bar) * .94;
    final style = TextStyle(
      fontFamily: displayFont,
      color: now ? FightColors.night : color,
      height: 1,
      fontWeight: FontWeight.w800,
    );
    final painter = TextPainter(
      text: TextSpan(
        text: word.toUpperCase(),
        style: style.copyWith(fontSize: fontSize),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    if (painter.width > size.width - 20) {
      fontSize *= (size.width - 20) / painter.width;
      painter
        ..text = TextSpan(
          text: word.toUpperCase(),
          style: style.copyWith(fontSize: fontSize),
        )
        ..layout();
    }
    painter
      ..paint(
        canvas,
        Offset(
          (size.width - painter.width) / 2,
          (size.height - bar - painter.height) / 2,
        ),
      )
      ..dispose();
  }

  static void _label(Canvas canvas, String text, Offset at, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(canvas, at.translate(-painter.width / 2, 0))
      ..dispose();
  }

  @override
  bool shouldRepaint(TrackPainter old) => true;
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
