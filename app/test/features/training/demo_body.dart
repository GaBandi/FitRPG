import 'dart:math';

import 'package:fitness_rpg/features/training/motion/pose.dart';

/// Künstlicher Körper in Seitenansicht für einen Kniewinkel in Grad,
/// übertragen aus `prototype/core/demo.js`.
Pose squatPose(double bend, {double? lean, bool feet = true}) {
  const aspect = 9 / 16, scale = 0.45;
  Point<double> at(Point<double> o, double deg, double l) =>
      o + Point(cos(deg * pi / 180) * l, sin(deg * pi / 180) * l);
  final fold = 180 - bend, shin = fold * 0.35;
  const an = Point(0.0, 0.0);
  final kn = at(an, -90 + shin, 0.43);
  final hip = at(kn, -90 - (fold - shin), 0.43);
  final trunk = lean ?? 5 + fold * 0.38;
  final sh = at(hip, -90 + trunk, 0.5);
  final el = at(sh, 60, 0.28), wr = at(el, -35, 0.25);
  final nose = at(sh, -75 + trunk * 0.6, 0.24);

  final image = List.filled(Joint.count, const PosePoint(0.5, 0.5, 0, 0));
  final world = List.filled(Joint.count, const PosePoint(0, 0, 0));
  void put(int i, Point<double> p, double z) {
    image[i] = PosePoint(
      0.5 + p.x * scale / aspect,
      0.9 + p.y * scale,
      z,
      0.95,
    );
    world[i] = PosePoint(p.x - hip.x, p.y - hip.y, z);
  }

  for (final (l, r, p) in [
    (Joint.shoulderL, Joint.shoulderR, sh),
    (Joint.elbowL, Joint.elbowR, el),
    (Joint.wristL, Joint.wristR, wr),
    (Joint.hipL, Joint.hipR, hip),
    (Joint.kneeL, Joint.kneeR, kn),
    (Joint.ankleL, Joint.ankleR, an),
  ]) {
    put(l, p, 0.15);
    put(r, p, -0.15);
  }
  put(Joint.nose, nose, 0);
  if (!feet) {
    for (final i in [Joint.ankleL, Joint.ankleR]) {
      image[i] = const PosePoint(0.1, 1.2, 0, 0.1);
    }
  }
  return Pose(image: image, world: world, aspect: aspect);
}

const standing = 172.0;

/// Kniewinkel [t] Sekunden nach Beginn einer sanften Kniebeuge.
double squatBend(double t, double seconds, {double dip = 80}) =>
    t < 0 || t > seconds
    ? standing
    : standing - (standing - dip) * (1 - cos(2 * pi * t / seconds)) / 2;
