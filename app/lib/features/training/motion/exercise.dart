import 'dart:math';

import 'pose.dart';

/// Was eine Übung in einem einzelnen Bild misst.
class Measure {
  const Measure({
    required this.quality,
    required this.bend,
    required this.lean,
    required this.startPose,
    required this.lostPose,
    this.kneeRatio,
  });

  /// Sichtbarkeit der nötigen Gelenke von 0 bis 1.
  final double quality;

  /// Winkel des Gelenks, das die Tiefe bestimmt, in Grad.
  final double bend;

  /// Neigung des Oberkörpers in Grad.
  final double lean;

  /// Der Körper steht so, dass eine Wiederholung beginnen kann.
  final bool startPose;

  /// Der Körper macht offensichtlich etwas anderes als die Übung.
  final bool lostPose;

  /// Knieabstand durch Knöchelabstand, nur von vorn messbar.
  final double? kneeRatio;
}

/// Ein Bild innerhalb einer Wiederholung. [p] ist 0 in der Startposition und
/// 1 bei voller Tiefe.
typedef RepFrame = ({double ms, double p, Measure m});

typedef Posture = ({double score, String hint});

/// Eine Übung, die `RepTracker` zählen kann.
///
/// Eine weitere Übung braucht nur eine neue Unterklasse. Die Messung für Liegestütze steht in `prototype/core/exercises.js`.
abstract class Exercise {
  const Exercise();

  /// Kennung wie in `content/data/exercises.json`.
  String get id;
  String get plural;

  /// Winkel in der Startposition: Startwert und erlaubter Bereich.
  ({double init, double min, double max}) get top;

  /// Winkel, ab dem die Tiefe voll zählt.
  double get full;

  /// Anteil des Wegs, ab dem es ein Treffer ist.
  double get minDepth;

  String get setupHint;
  String get startHint;

  Measure measure(Pose pose);

  /// Haltung über die ganze Wiederholung, null wenn sie nicht messbar war.
  Posture? posture(List<RepFrame> frames);
}

typedef _Side = ({int shoulder, int hip, int knee, int ankle});

const _Side _left = (
  shoulder: Joint.shoulderL,
  hip: Joint.hipL,
  knee: Joint.kneeL,
  ankle: Joint.ankleL,
);
const _Side _right = (
  shoulder: Joint.shoulderR,
  hip: Joint.hipR,
  knee: Joint.kneeR,
  ankle: Joint.ankleR,
);

/// Mittel aus beiden Seiten, die besser sichtbare zählt deutlich mehr.
double _bothSides(
  Pose pose,
  List<int> Function(_Side) joints,
  double Function(_Side) value,
) {
  double weight(_Side s) =>
      pow(
        joints(s).map((i) => pose.image[i].visibility).reduce(min),
        3,
      ).toDouble() +
      1e-6;
  final l = weight(_left), r = weight(_right);
  return (l * value(_left) + r * value(_right)) / (l + r);
}

/// Sichtbarkeit einer Seite, 0 wenn eins ihrer Gelenke aus dem Bild ragt.
double _quality(Pose pose, List<int> joints) => joints
    .map((i) => pose.image[i].inFrame ? pose.image[i].visibility : 0.0)
    .reduce(min);

class Squat extends Exercise {
  const Squat();

  @override
  String get id => 'squat';
  @override
  String get plural => 'Kniebeugen';
  @override
  ({double init, double min, double max}) get top =>
      (init: 168, min: 150, max: 180);
  @override
  double get full => 95;
  @override
  double get minDepth => 0.6;
  @override
  String get setupHint =>
      'Stell dich so hin, dass Schultern bis Knie im Bild sind.';
  @override
  String get startHint => 'Stell dich aufrecht hin.';

  @override
  Measure measure(Pose pose) {
    // Füße sind nicht nötig: Fehlen sie, folgt der Kniewinkel aus der Neigung
    // des Oberschenkels. So kann man näher am Handy stehen.
    final l = _quality(pose, [_left.shoulder, _left.hip, _left.knee]);
    final r = _quality(pose, [_right.shoulder, _right.hip, _right.knee]);
    final side = l > r ? _left : _right;
    final feet = ramp(
      max(
        _quality(pose, [_left.hip, _left.knee, _left.ankle]),
        _quality(pose, [_right.hip, _right.knee, _right.ankle]),
      ),
      0.4,
      0.7,
    );
    var bend = 0.0;
    if (feet > 0) {
      bend +=
          feet *
          _bothSides(
            pose,
            (s) => [s.hip, s.knee, s.ankle],
            (s) =>
                (angle(pose.p2(s.hip), pose.p2(s.knee), pose.p2(s.ankle)) +
                    angle(pose.p3(s.hip), pose.p3(s.knee), pose.p3(s.ankle))) /
                2,
          );
    }
    if (feet < 1) {
      final thigh = _bothSides(
        pose,
        (s) => [s.hip, s.knee],
        (s) =>
            (tilt(pose.p2(s.hip), pose.p2(s.knee)) +
                tilt(pose.p3(s.hip), pose.p3(s.knee))) /
            2,
      );
      bend += (1 - feet) * (176 - 1.2 * thigh);
    }
    final lean = tilt(
      midpoint(pose.p3(Joint.shoulderL), pose.p3(Joint.shoulderR)),
      midpoint(pose.p3(Joint.hipL), pose.p3(Joint.hipR)),
    );
    double? kneeRatio;
    if (pose.yaw < 40 && feet > 0.5) {
      double gap(int i, int j) => (pose.p2(i).x - pose.p2(j).x).abs();
      final ankles = gap(Joint.ankleL, Joint.ankleR);
      if (ankles > 0.03) kneeRatio = gap(Joint.kneeL, Joint.kneeR) / ankles;
    }
    return Measure(
      quality: max(l, r),
      bend: bend,
      lean: lean,
      kneeRatio: kneeRatio,
      startPose: lean < 40 && tilt(pose.p3(side.hip), pose.p3(side.knee)) < 45,
      lostPose: lean > 80,
    );
  }

  @override
  Posture? posture(List<RepFrame> frames) {
    final deep = frames.where((f) => f.p > 0.4).toList();
    if (deep.isEmpty) return null;
    final lean = ramp(percentile(deep.map((f) => f.m.lean), 0.8), 75, 48);
    final ratios = deep.map((f) => f.m.kneeRatio).nonNulls.toList();
    final knees = ratios.length > deep.length / 2
        ? ramp(percentile(ratios, 0.2), 0.55, 0.9)
        : 1.0;
    return knees < lean
        ? (score: knees, hint: 'Knie nach außen drücken')
        : (score: lean, hint: 'Oberkörper aufrechter halten');
  }
}
