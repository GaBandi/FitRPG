import 'dart:math';

/// Nummern der verwendeten MediaPipe-Körperpunkte.
abstract final class Joint {
  static const nose = 0;
  static const shoulderL = 11, shoulderR = 12;
  static const elbowL = 13, elbowR = 14;
  static const wristL = 15, wristR = 16;
  static const hipL = 23, hipR = 24;
  static const kneeL = 25, kneeR = 26;
  static const ankleL = 27, ankleR = 28;
  static const count = 33;
}

class PosePoint {
  const PosePoint(this.x, this.y, this.z, [this.visibility = 1]);

  final double x, y, z, visibility;

  bool get inFrame => within(0.02);

  /// Liegt der Punkt im Bild oder höchstens [pad] (Anteil des Bilds) daneben?
  bool within(double pad) => x > -pad && x < 1 + pad && y > -pad && y < 1 + pad;
}

/// Ein erkannter Körper: [image] in Bildanteilen von 0 bis 1, [world] in
/// Metern, [aspect] ist Breite durch Höhe des aufrechten Bilds.
class Pose {
  const Pose({required this.image, required this.world, required this.aspect});

  final List<PosePoint> image;
  final List<PosePoint> world;
  final double aspect;

  PosePoint p2(int i) => PosePoint(image[i].x * aspect, image[i].y, 0);
  PosePoint p3(int i) => world[i];

  /// 0 = frontal zur Kamera, 90 = genau seitlich.
  double get yaw {
    double d(double Function(PosePoint) v) =>
        (v(world[Joint.shoulderR]) - v(world[Joint.shoulderL])).abs() +
        (v(world[Joint.hipR]) - v(world[Joint.hipL])).abs();
    return atan2(d((p) => p.z), d((p) => p.x)) * _deg;
  }
}

/// Ein Kamerabild nach der Erkennung. [pose] fehlt, wenn niemand zu sehen ist.
class PoseFrame {
  const PoseFrame(this.ms, this.pose);

  final double ms;
  final Pose? pose;
}

const _deg = 180 / pi;

/// 0 bei [a], 1 bei [b], linear dazwischen. [a] darf größer als [b] sein.
double ramp(double v, double a, double b) =>
    ((v - a) / (b - a)).clamp(0.0, 1.0);

PosePoint midpoint(PosePoint a, PosePoint b) =>
    PosePoint((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2);

/// Winkel ABC am Punkt [b] in Grad.
double angle(PosePoint a, PosePoint b, PosePoint c) {
  final (ux, uy, uz) = (a.x - b.x, a.y - b.y, a.z - b.z);
  final (vx, vy, vz) = (c.x - b.x, c.y - b.y, c.z - b.z);
  final n =
      sqrt(ux * ux + uy * uy + uz * uz) * sqrt(vx * vx + vy * vy + vz * vz);
  if (n < 1e-9) return double.nan;
  return acos(((ux * vx + uy * vy + uz * vz) / n).clamp(-1.0, 1.0)) * _deg;
}

/// Neigung gegen die Senkrechte: 0 = aufrecht, 90 = waagerecht.
double tilt(PosePoint top, PosePoint bottom) {
  final (x, y, z) = (bottom.x - top.x, bottom.y - top.y, bottom.z - top.z);
  final n = sqrt(x * x + y * y + z * z);
  if (n < 1e-9) return double.nan;
  return acos((y.abs() / n).clamp(0.0, 1.0)) * _deg;
}

double percentile(Iterable<double> values, double q) {
  final sorted = [...values]..sort();
  return sorted[min(sorted.length - 1, (q * sorted.length).floor())];
}
