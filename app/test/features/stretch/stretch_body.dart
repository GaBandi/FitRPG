import 'dart:math';

import 'package:fitness_rpg/features/stretch/stretch.dart';
import 'package:fitness_rpg/features/training/motion/pose.dart';

typedef _P = Point<double>;

/// Künstlicher Körper beim Dehnen, übertragen aus `prototype/core/demo.js`.
/// [depth] ist 0 im Stand und 1 in voller Dehnung, [noise] zittert im Bild.
Pose stretchPose(
  String id,
  double depth, {
  BodySide side = BodySide.left,
  double Function()? noise,
}) {
  const aspect = 9 / 16, scale = .42;
  _P at(_P o, double deg, double l) =>
      o + _P(cos(deg * pi / 180) * l, sin(deg * pi / 180) * l);
  final own = side == BodySide.left ? 0 : 1, other = 1 - own;
  final joints = <int, _P>{};
  void put(int left, int which, _P p) => joints[left + which] = p;

  if (id == 'sidebend') {
    final s = own == 0 ? 1.0 : -1.0, lean = s * depth * 26, up = -90 + lean;
    final mid = at(const _P(0, -.9), up, .5);
    for (final (i, d) in [(0, 1.0), (1, -1.0)]) {
      put(Joint.hipL, i, _P(d * .11, -.9));
      put(Joint.kneeL, i, _P(d * .13, -.45));
      put(Joint.ankleL, i, _P(d * .14, 0));
      put(Joint.shoulderL, i, at(mid, lean + (d > 0 ? 0 : 180), .18));
    }
    final rise = 70 + depth * 95;
    final arm = at(joints[Joint.shoulderL + other]!, 90 + s * rise, .28);
    put(Joint.elbowL, other, arm);
    put(Joint.wristL, other, at(arm, 90 + s * (rise + 22 * depth), .25));
    final low = at(joints[Joint.shoulderL + own]!, 90 - s * 40, .28);
    put(Joint.elbowL, own, low);
    put(Joint.wristL, own, at(low, 90 + s * 50, .22));
    joints[Joint.nose] = at(mid, up, .24);
  } else {
    final extend = -5 + depth * 33;
    final high = cos(extend * pi / 180) * .43 + .06;
    final fore = asin((high - .43) / .43) * 180 / pi;
    const knee = _P(.47, -.43);
    final hip = at(knee, 180 + fore, .43), back = at(hip, 90 + extend, .43);
    final shoulder = at(hip, -92, .5), elbow = at(shoulder, 75, .28);
    put(Joint.ankleL, own, const _P(.45, 0));
    put(Joint.kneeL, own, knee);
    put(Joint.kneeL, other, back);
    put(Joint.ankleL, other, at(back, 178, .4));
    for (final i in [0, 1]) {
      put(Joint.hipL, i, hip);
      put(Joint.shoulderL, i, shoulder);
      put(Joint.elbowL, i, elbow);
      put(Joint.wristL, i, at(elbow, 25, .25));
    }
    joints[Joint.nose] = at(shoulder, -80, .24);
  }

  final image = List.filled(Joint.count, const PosePoint(.5, .5, 0, 0));
  final world = List.filled(Joint.count, const PosePoint(0, 0, 0));
  for (final MapEntry(key: i, value: p) in joints.entries) {
    final z = id == 'sidebend' || i == Joint.nose
        ? 0.0
        : i.isOdd
        ? .15
        : -.15;
    image[i] = PosePoint(
      .5 + p.x * scale / aspect + (noise?.call() ?? 0),
      .9 + p.y * scale + (noise?.call() ?? 0),
      z,
      .95,
    );
    world[i] = PosePoint(p.x, p.y, z);
  }
  return Pose(image: image, world: world, aspect: aspect);
}
