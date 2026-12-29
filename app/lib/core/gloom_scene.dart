import 'package:material_ui/material_ui.dart';

import 'comic.dart';

/// Das Tal bei Nacht: Mond, Berge, eine Burg mit Licht im Fenster und Nebel.
/// Reine Stimmung, ohne Inhalt für die Sprachausgabe.
class GloomScene extends StatelessWidget {
  const GloomScene({super.key, this.height = 132});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: const CustomPaint(size: Size.infinite, painter: _ScenePainter()),
  );
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter();

  static const _window = Color(0xFFFFB13D);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final area = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(area)
      ..drawRect(
        area,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, .55, 1],
            colors: [Color(0xFF14101F), Color(0xFF3A2347), Color(0xFF7A2E3C)],
          ).createShader(area),
      );

    final moon = Offset(w * .72, h * .36);
    canvas
      ..drawCircle(
        moon,
        h * .5,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x66E9DDC0), Color(0x00E9DDC0)],
          ).createShader(Rect.fromCircle(center: moon, radius: h * .5)),
      )
      ..drawCircle(moon, h * .2, Paint()..color = const Color(0xFFE6DABB));
    for (final (x, y, r) in [
      (-.07, -.05, .04),
      (.06, .04, .055),
      (.03, -.1, .025),
    ]) {
      canvas.drawCircle(
        moon.translate(h * x, h * y),
        h * r,
        Paint()..color = const Color(0xFFCBBD9C),
      );
    }

    Path ridge(List<(double, double)> points) {
      final path = Path()..moveTo(0, h);
      for (final (x, y) in points) {
        path.lineTo(w * x, h * y);
      }
      return path
        ..lineTo(w, h)
        ..close();
    }

    canvas
      ..drawPath(
        ridge(const [
          (0, .62), (.09, .44), (.16, .58), (.27, .34), (.4, .62), //
          (.5, .5), (.62, .7), (.76, .52), (.88, .66), (1, .46),
        ]),
        Paint()..color = const Color(0xFF2B1D38),
      )
      ..drawPath(
        ridge(const [
          (0, .8), (.14, .7), (.24, .74), (.38, .84), (.6, .8), //
          (.8, .88), (1, .74),
        ]),
        Paint()..color = const Color(0xFF17111F),
      );

    // Burg auf dem linken Hügel
    final dark = Paint()..color = const Color(0xFF17111F);
    void tower(double x, double top, double width) => canvas
      ..drawRect(Rect.fromLTRB(w * x, h * top, w * x + h * width, h * .8), dark)
      ..drawPath(
        Path()
          ..moveTo(w * x - h * .03, h * top)
          ..lineTo(w * x + h * width / 2, h * (top - .2))
          ..lineTo(w * x + h * (width + .03), h * top)
          ..close(),
        dark,
      );
    tower(.14, .42, .11);
    tower(.19, .54, .2);
    tower(.27, .48, .1);
    for (final (x, y) in [(.155, .5), (.215, .62), (.28, .57)]) {
      final at = Rect.fromLTWH(w * x, h * y, h * .03, h * .07);
      canvas
        ..drawRect(
          at.inflate(3),
          Paint()
            ..color = _window.withValues(alpha: .5)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        )
        ..drawRect(at, Paint()..color = _window);
    }

    // Fledermäuse vor dem Mond
    for (final (x, y, s) in [(.6, .2, .07), (.69, .32, .1), (.5, .32, .05)]) {
      final c = Offset(w * x, h * y), r = h * s;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy + r * .35)
          ..quadraticBezierTo(
            c.dx - r * .5,
            c.dy - r * .1,
            c.dx - r * 1.3,
            c.dy + r * .3,
          )
          ..quadraticBezierTo(
            c.dx - r,
            c.dy - r * .7,
            c.dx - r * .25,
            c.dy - r * .15,
          )
          ..lineTo(c.dx, c.dy - r * .3)
          ..lineTo(c.dx + r * .25, c.dy - r * .15)
          ..quadraticBezierTo(
            c.dx + r,
            c.dy - r * .7,
            c.dx + r * 1.3,
            c.dy + r * .3,
          )
          ..quadraticBezierTo(
            c.dx + r * .5,
            c.dy - r * .1,
            c.dx,
            c.dy + r * .35,
          )
          ..close(),
        Paint()..color = ComicColors.ink,
      );
    }

    // Kahler Baum rechts vorn
    canvas.drawPath(
      Path()
        ..moveTo(w * .92, h)
        ..lineTo(w * .92, h * .55)
        ..lineTo(w * .895, h * .3)
        ..moveTo(w * .92, h * .62)
        ..lineTo(w * .96, h * .42)
        ..lineTo(w * .955, h * .26)
        ..moveTo(w * .92, h * .7)
        ..lineTo(w * .87, h * .52),
      Paint()
        ..color = ComicColors.ink
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = h * .035,
    );

    // Bodennebel, der in den Kasten ausläuft
    canvas
      ..drawRect(
        area,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [.62, 1],
            colors: [Color(0x00211D2B), ComicColors.card],
          ).createShader(area),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) => false;
}
