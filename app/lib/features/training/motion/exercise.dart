import 'dart:math';

import 'phone_turn.dart';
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
    this.line,
    this.sag = 0,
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

  /// Knick in der Körperlinie in Grad, nur von der Seite messbar.
  final double? line;

  /// Positiv, wenn die Hüfte unter der Körperlinie hängt.
  final double sag;
}

/// Ein Bild innerhalb einer Wiederholung. [p] ist 0 in der Startposition und
/// 1 bei voller Tiefe.
typedef RepFrame = ({double ms, double p, Measure m});

typedef Posture = ({double score, String hint});

/// Eine Übung, die `RepTracker` zählen kann.
///
/// Eine weitere Übung braucht nur eine neue Unterklasse und einen Platz in
/// [exercises].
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

  /// Das Handy soll quer stehen.
  bool get landscape => false;

  /// Die Wiederholung beginnt mit dem Weg nach oben, wie beim Sit-up.
  bool get upFirst => false;

  /// Bewegung in Worten, zu Beginn jeder Runde.
  String get moveCall => 'Langsam runter, langsam hoch.';

  /// Zuruf und Hinweis, wenn der Weg zu kurz war.
  String get furtherCall => 'Tiefer';
  String get furtherHint => 'Geh tiefer';

  /// Was am meisten Schaden macht.
  String get advice => 'Langsam und tief macht am meisten Schaden.';

  /// Wie weit das Bild gedreht werden muss, damit unten unten ist. Null, wenn
  /// die Haltung nichts Klares verrät.
  int? missingTurn(Pose pose) => PhoneTurnFinder.missingTurn(pose);

  /// Wohin mit dem Handy, für die Seite vor dem Start.
  String get placeHint;

  String get setupHint;
  String get startHint;
  String get unclearHint;

  /// Gelenke, die im Bild sein müssen.
  List<int> get needed;

  /// So weit dürfen sie über den Bildrand ragen, als Anteil des Bilds.
  double get edge => 0.02;

  Measure measure(Pose pose);

  /// Haltung über die ganze Wiederholung, null wenn sie nicht messbar war.
  Posture? posture(List<RepFrame> frames);
}

/// Alle Übungen, die die Kamera zählt.
const List<Exercise> exercises = [Squat(), Pushup(), Situp()];

typedef _Side = ({
  int shoulder,
  int elbow,
  int wrist,
  int hip,
  int knee,
  int ankle,
});

const _Side _left = (
  shoulder: Joint.shoulderL,
  elbow: Joint.elbowL,
  wrist: Joint.wristL,
  hip: Joint.hipL,
  knee: Joint.kneeL,
  ankle: Joint.ankleL,
);
const _Side _right = (
  shoulder: Joint.shoulderR,
  elbow: Joint.elbowR,
  wrist: Joint.wristR,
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
double _quality(Pose pose, List<int> joints, [double pad = 0.02]) => joints
    .map((i) => pose.image[i].within(pad) ? pose.image[i].visibility : 0.0)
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
  String get unclearHint => 'Nicht alles im Bild. Geh etwas zurück.';
  @override
  String get placeHint =>
      'Stell das Handy hochkant auf Hüfthöhe und geh zurück, bis Schultern bis '
      'Knie im Bild sind.';
  @override
  List<int> get needed => const [
    Joint.shoulderL, Joint.shoulderR, Joint.hipL, Joint.hipR, //
    Joint.kneeL, Joint.kneeR,
  ];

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

class Pushup extends Exercise {
  const Pushup();

  @override
  String get id => 'pushup';
  @override
  String get plural => 'Liegestütze';
  @override
  ({double init, double min, double max}) get top =>
      (init: 155, min: 135, max: 178);
  @override
  double get full => 90;
  @override
  double get minDepth => 0.6;
  @override
  bool get landscape => true;
  @override
  String get placeHint =>
      'Stell das Handy quer auf den Boden, vor dich oder neben dich. Schultern '
      'und Hände müssen ins Bild. Von der Seite mit Beinen zählt auch deine '
      'Haltung.';
  @override
  String get setupHint =>
      'Stell das Handy quer hin, Schultern und Hände ins Bild.';
  @override
  String get startHint => 'Geh in die Stützposition, Arme gestreckt.';
  @override
  String get unclearHint => 'Schultern und Hände ins Bild. Geh etwas zurück.';
  @override
  List<int> get needed => const [
    Joint.shoulderL, Joint.shoulderR, Joint.elbowL, Joint.elbowR, //
    Joint.wristL, Joint.wristR,
  ];
  @override
  double get edge => 0.15;

  static List<int> _arm(_Side s) => [s.shoulder, s.elbow, s.wrist];

  /// Höhe der Schulter über der Hand, gemessen an der Armlänge.
  ///
  /// Von vorn zeigen die Ellbogen zur Kamera oder verdecken die Hände, dann
  /// springt der gemessene Winkel. Die Höhe bleibt ruhig, weil die Hände am
  /// Boden stehen.
  static double _reach(Pose pose, _Side s) {
    double gap(int i, int j) {
      final a = pose.p3(i), b = pose.p3(j);
      return sqrt(pow(a.x - b.x, 2) + pow(a.y - b.y, 2) + pow(a.z - b.z, 2));
    }

    return (pose.p3(s.wrist).y - pose.p3(s.shoulder).y) /
        (gap(s.shoulder, s.elbow) + gap(s.elbow, s.wrist));
  }

  @override
  Measure measure(Pose pose) {
    // Nur Arme und Schultern sind nötig, Hüfte und Beine dürfen fehlen.
    final l = _quality(pose, _arm(_left), edge);
    final r = _quality(pose, _arm(_right), edge);
    final side = l > r ? _left : _right;
    final front = 0.6 * ramp(pose.yaw, 60, 30);
    final height = _bothSides(pose, _arm, (s) => _reach(pose, s));
    final elbow = _bothSides(
      pose,
      _arm,
      (s) =>
          (angle(pose.p2(s.shoulder), pose.p2(s.elbow), pose.p2(s.wrist)) +
              angle(pose.p3(s.shoulder), pose.p3(s.elbow), pose.p3(s.wrist))) /
          2,
    );
    // 15 Grad mehr, weil die Ellbogen nach außen zeigen.
    final fromHeight = 2 * asin(height.clamp(0.0, 1.0)) * 180 / pi + 15;
    final lean = tilt(
      midpoint(pose.p3(Joint.shoulderL), pose.p3(Joint.shoulderR)),
      midpoint(pose.p3(Joint.hipL), pose.p3(Joint.hipR)),
    );
    // Körperlinie nur, wenn die Kamera genug von der Seite schaut. Auf Knien
    // zählt das Knie statt des Knöchels.
    double? line;
    var sag = 0.0;
    final knee = pose.image[side.knee], ankle = pose.image[side.ankle];
    if (pose.yaw > 35 &&
        pose.image[side.hip].inFrame &&
        knee.inFrame &&
        knee.visibility > 0.4) {
      final onKnees =
          angle(pose.p3(side.hip), pose.p3(side.knee), pose.p3(side.ankle)) <
              125 ||
          ankle.visibility < 0.4 ||
          !ankle.inFrame;
      final s = pose.p2(side.shoulder), h = pose.p2(side.hip);
      final e = pose.p2(onKnees ? side.knee : side.ankle);
      line = 180 - angle(s, h, e);
      final k = (e.x - s.x).abs() > 1e-3 ? (h.x - s.x) / (e.x - s.x) : 0.5;
      sag = h.y - (s.y + k * (e.y - s.y));
    }
    return Measure(
      quality: max(l, r),
      bend: (1 - front) * elbow + front * fromHeight,
      lean: lean,
      line: line,
      sag: sag,
      startPose: lean > 48 && height > 0.6,
      lostPose: lean < 30,
    );
  }

  @override
  Posture? posture(List<RepFrame> frames) {
    final seen = [
      for (final f in frames)
        if (f.m.line != null) f.m,
    ];
    // Von vorn nicht messbar, also nicht bestrafen.
    if (seen.isEmpty || seen.length < frames.length / 2) return null;
    final sag = seen.fold(0.0, (sum, m) => sum + m.sag);
    return (
      score: ramp(percentile(seen.map((m) => m.line!), 0.75), 38, 14),
      hint: sag > 0
          ? 'Hüfte hängt durch, Bauch anspannen'
          : 'Hüfte tiefer, Körper gerade halten',
    );
  }
}

class Situp extends Exercise {
  const Situp();

  @override
  String get id => 'situp';
  @override
  String get plural => 'Sit-ups';

  /// Gemessen wird die Neigung des Oberkörpers: 90 ist flach am Boden, 0
  /// aufrecht. Die Hüfte taugt nicht, ihr Winkel hängt von den Füßen ab.
  @override
  ({double init, double min, double max}) get top =>
      (init: 84, min: 70, max: 90);
  @override
  double get full => 30;
  @override
  double get minDepth => 0.6;
  @override
  bool get landscape => true;
  @override
  bool get upFirst => true;
  @override
  String get moveCall => 'Langsam hoch, langsam runter.';
  @override
  String get furtherCall => 'Höher';
  @override
  String get furtherHint => 'Komm weiter hoch';
  @override
  String get advice => 'Langsam und weit hoch macht am meisten Schaden.';
  @override
  String get placeHint =>
      'Stell das Handy quer auf den Boden und leg dich seitlich davor auf den '
      'Rücken, Knie angestellt. Kopf bis Knie müssen ins Bild, auch wenn du '
      'aufrecht sitzt.';
  @override
  String get setupHint =>
      'Stell das Handy quer hin und leg dich seitlich davor auf den Rücken.';
  @override
  String get startHint =>
      'Leg dich seitlich zum Handy auf den Rücken, Knie angestellt.';
  @override
  String get unclearHint => 'Schultern bis Knie ins Bild. Geh etwas zurück.';
  @override
  List<int> get needed => const [
    Joint.shoulderL, Joint.shoulderR, Joint.hipL, Joint.hipR, //
    Joint.kneeL, Joint.kneeR,
  ];

  @override
  int? missingTurn(Pose pose) => PhoneTurnFinder.turnFromKnees(pose);

  @override
  Measure measure(Pose pose) {
    final l = _quality(pose, [_left.shoulder, _left.hip, _left.knee]);
    final r = _quality(pose, [_right.shoulder, _right.hip, _right.knee]);
    final side = l > r ? _left : _right;
    final lean = _bothSides(
      pose,
      (s) => [s.shoulder, s.hip],
      (s) =>
          (tilt(pose.p2(s.shoulder), pose.p2(s.hip)) +
              tilt(pose.p3(s.shoulder), pose.p3(s.hip))) /
          2,
    );
    // Auf dem Rücken mit angestellten Beinen liegt das Knie über der Hüfte. Im
    // Stand, im Stütz und auf dem Bauch nicht.
    final kneeUp = pose.p3(side.hip).y - pose.p3(side.knee).y;
    return Measure(
      quality: max(l, r),
      bend: lean,
      lean: lean,
      // Von vorn oder hinten ist die Neigung nicht zu messen.
      startPose: kneeUp > 0.12 && pose.yaw > 35,
      lostPose: kneeUp < -0.12,
    );
  }

  /// Der Weg nach oben und das Tempo sagen schon alles, was die Kamera hier
  /// sicher sieht.
  @override
  Posture? posture(List<RepFrame> frames) => null;
}
