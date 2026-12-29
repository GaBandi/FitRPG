import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../training/fight/fight_colors.dart';
import 'hold_tracker.dart';

/// Haltekreis: füllt sich nur beim ruhigen Halten. Die Fläche innen wächst
/// beim Einatmen und schrumpft beim Ausatmen.
class HoldRing extends StatelessWidget {
  const HoldRing({super.key, required this.heldMs, required this.active});

  final double heldMs;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final left = ((HoldTracker.holdMs - heldMs) / 1000).ceil();
    final word = left == 0
        ? 'Fertig'
        : active
        ? (breath(heldMs).inhale ? 'Einatmen' : 'Ausatmen')
        : heldMs > 0
        ? 'Wartet'
        : '';
    return Center(
      child: AspectRatio(
        aspectRatio: 1,
        child: CustomPaint(
          painter: _RingPainter(heldMs: heldMs, active: active),
          child: FractionallySizedBox(
            widthFactor: .56,
            heightFactor: .56,
            child: FittedBox(
              child: Column(
                children: [
                  Text(
                    '$left',
                    style: const TextStyle(
                      color: FightColors.text,
                      fontSize: 100,
                      height: 1,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(
                    width: 160,
                    height: 34,
                    child: Text(
                      word,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: FightColors.text,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.heldMs, required this.active});

  final double heldMs;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.shortestSide * .09;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - width / 2;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width;
    canvas.drawCircle(center, radius, line..color = FightColors.night);
    if (active) {
      canvas.drawCircle(
        center,
        (radius - width * .75) * (.7 + .3 * breath(heldMs).full),
        Paint()..color = FightColors.line,
      );
    }
    if (heldMs > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -pi / 2,
        2 * pi * min(1, heldMs / HoldTracker.holdMs),
        false,
        line..color = active ? FightColors.gold : FightColors.muted,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.heldMs != heldMs || old.active != active;
}

/// Figur, die eine Dehnübung zeigt: Seitbeuge von vorn, Hüftbeuger von der
/// Seite. Maße in Metern, der Boden liegt bei 0.
class StretchFigure extends CustomPainter {
  const StretchFigure(this.id);

  final String id;

  static const _bend = (
    height: 1.95,
    head: Offset(.31, -1.53),
    body: [
      [Offset(-.11, -.9), Offset(-.13, -.45), Offset(-.14, 0)],
      [Offset(.11, -.9), Offset(.13, -.45), Offset(.14, 0)],
    ],
    trunk: [Offset(0, -.88), Offset(.2, -1.32)],
    work: [Offset(.02, -1.42), Offset(-.13, -1.66), Offset(.04, -1.85)],
    arm: [Offset(.34, -1.25), Offset(.46, -1.02), Offset(.22, -.9)],
  );
  static const _lunge = (
    height: 1.4,
    head: Offset(.05, -1.2),
    body: [
      [Offset(.02, -.47), Offset(.45, -.45), Offset(.43, 0), Offset(.6, 0)],
    ],
    trunk: [Offset(.02, -.5), Offset(0, -.95)],
    work: [Offset(.02, -.47), Offset(-.18, -.07), Offset(-.6, -.04)],
    arm: [Offset(.02, -.92), Offset(.1, -.68), Offset(.33, -.55)],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final f = id == 'sidebend' ? _bend : _lunge;
    final scale = min(size.height / (f.height + .15), size.width / 1.45);
    final origin = Offset(size.width / 2, size.height - .1 * scale);
    Offset at(Offset p) => origin + p * scale;
    void limb(List<Offset> points, Color color, double width) {
      final path = Path()..moveTo(at(points.first).dx, at(points.first).dy);
      for (final p in points.skip(1)) {
        path.lineTo(at(p).dx, at(p).dy);
      }
      for (final (c, w) in [
        (ComicColors.ink, width * scale + 5),
        (color, width * scale),
      ]) {
        canvas.drawPath(
          path,
          Paint()
            ..color = c
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = w,
        );
      }
    }

    for (final leg in f.body) {
      limb(leg, const Color(0xFF6D7380), .12);
    }
    if (id != 'sidebend') limb(f.work, ComicColors.ember, .12);
    limb(f.trunk, const Color(0xFF8D919C), .26);
    if (id == 'sidebend') limb(f.work, ComicColors.ember, .09);
    limb(f.arm, ComicColors.text, .09);
    canvas
      ..drawCircle(
        at(f.head),
        .13 * scale + 2.5,
        Paint()..color = ComicColors.ink,
      )
      ..drawCircle(at(f.head), .13 * scale, Paint()..color = ComicColors.text);
  }

  @override
  bool shouldRepaint(StretchFigure old) => old.id != id;
}
