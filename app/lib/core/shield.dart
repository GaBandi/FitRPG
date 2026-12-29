import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'comic.dart';

/// Rundschild aus Eisen. Der glühende Ring am Rand zeigt [progress].
class ShieldRing extends StatelessWidget {
  const ShieldRing({
    super.key,
    required this.progress,
    required this.child,
    this.size = 252,
  });

  final double progress, size;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: progress.clamp(0, 1)),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, value, child) =>
          CustomPaint(painter: _RingPainter(value), child: child),
      child: Padding(
        padding: EdgeInsets.all(size * .19),
        child: Center(
          child: FittedBox(fit: BoxFit.scaleDown, child: child),
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide, c = size.center(Offset.zero);
    Paint stroke(double width, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = color;
    final glow = Rect.fromCircle(center: c, radius: s * .75);
    final plate = Rect.fromCircle(center: c, radius: s * .4);
    canvas
      ..drawCircle(
        c,
        s * .75,
        Paint()
          ..shader = const RadialGradient(
            stops: [.5, 1],
            colors: [Color(0x40FF6A2F), Color(0x00FF6A2F)],
          ).createShader(glow),
      )
      ..drawCircle(c, s * .445, stroke(s * .1, ComicColors.ink))
      ..drawCircle(
        c,
        s * .39,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-.25, -.45),
            radius: 1,
            colors: [Color(0xFF3F434D), Color(0xFF191B20)],
          ).createShader(plate),
      )
      ..drawCircle(c, s * .37, stroke(s * .05, const Color(0xFF555A66)))
      ..drawCircle(c, s * .342, stroke(s * .01, ComicColors.ink));
    for (var i = 0; i < 8; i++) {
      final at = c + Offset.fromDirection(pi / 8 + i * pi / 4, s * .37);
      canvas
        ..drawCircle(at, s * .02, Paint()..color = ComicColors.ink)
        ..drawCircle(at, s * .014, Paint()..color = const Color(0xFFA9ADB8));
    }
    if (progress <= 0) return;
    final ring = Rect.fromCircle(center: c, radius: s * .445);
    canvas.drawArc(
      ring,
      -pi / 2,
      2 * pi * progress,
      false,
      stroke(s * .088, ComicColors.ember),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}

/// Kleiner Wappenschild, zum Beispiel für den Zähler im Kampf.
class ShieldBadge extends StatelessWidget {
  const ShieldBadge({super.key, required this.child, this.height = 64});

  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: height * .94,
    height: height,
    child: CustomPaint(
      painter: const _BadgePainter(),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          height * .13,
          height * .08,
          height * .13,
          height * .2,
        ),
        child: Center(child: FittedBox(child: child)),
      ),
    ),
  );
}

class _BadgePainter extends CustomPainter {
  const _BadgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(w * .05, h * .05)
      ..lineTo(w * .95, h * .05)
      ..lineTo(w * .95, h * .52)
      ..cubicTo(w * .95, h * .78, w * .7, h * .9, w * .5, h * .97)
      ..cubicTo(w * .3, h * .9, w * .05, h * .78, w * .05, h * .52)
      ..close();
    canvas
      ..drawPath(path, Paint()..color = const Color(0xFF23252B))
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = h * .055
          ..color = const Color(0xFF8D919C),
      );
  }

  @override
  bool shouldRepaint(_BadgePainter old) => false;
}
