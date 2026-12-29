import 'dart:math';

import '../training/motion/pose.dart';

enum BodySide {
  left('links'),
  right('rechts');

  const BodySide(this.label);

  final String label;
}

/// Was eine Dehnübung in einem einzelnen Bild misst.
class StretchMeasure {
  const StretchMeasure({
    required this.quality,
    required this.side,
    required this.angleOk,
    required this.enter,
    required this.stay,
    required this.still,
  });

  /// Sichtbarkeit der nötigen Gelenke, 0 wenn eins aus dem Bild ragt.
  final double quality;
  final BodySide side;

  /// Der Körper ist richtig zur Kamera gedreht.
  final bool angleOk;

  /// Die Position ist eingenommen. [stay] ist großzügiger, damit sie nicht an
  /// der Grenze flackert. Mehr Tiefe bringt nie einen Vorteil.
  final bool enter, stay;

  /// Werte in Grad, die beim ruhigen Halten gleich bleiben.
  final List<double> still;
}

/// Eine Dehnübung, deren Halten `HoldTracker` misst. Übertragen aus
/// `prototype/core/stretches.js`, Änderungen bitte an beiden Stellen.
abstract class Stretch {
  const Stretch();

  String get id;
  String get name;

  /// So geht es, für die Seite vor dem Start.
  String get guide;
  String get placeHint;

  String get setupHint;
  String get angleHint;
  String get startHint;
  String get switchHint;

  /// Die zweite Seite muss die andere Richtung sein.
  bool get opposite;

  StretchMeasure measure(Pose pose);
}

const List<Stretch> stretches = [SideBend(), HipFlexor()];

const _deg = 180 / pi;

double _seen(Pose pose, List<int> joints) => joints
    .map((i) => pose.image[i].inFrame ? pose.image[i].visibility : 0.0)
    .reduce(min);

typedef _Trunk = ({
  PosePoint shoulder,
  PosePoint hip,
  double place,
  double height,
});

/// Rumpf im Bild. Die Lage der Hüfte zählt mit, damit auch ein Schritt als
/// Unruhe gilt.
_Trunk _trunk(Pose pose) {
  final shoulder = midpoint(pose.p2(Joint.shoulderL), pose.p2(Joint.shoulderR));
  final hip = midpoint(pose.p2(Joint.hipL), pose.p2(Joint.hipR));
  final size = max(
    1e-6,
    sqrt(pow(shoulder.x - hip.x, 2) + pow(shoulder.y - hip.y, 2)),
  );
  return (
    shoulder: shoulder,
    hip: hip,
    place: hip.x / size * _deg,
    height: hip.y / size * _deg,
  );
}

class SideBend extends Stretch {
  const SideBend();

  @override
  String get id => 'sidebend';
  @override
  String get name => 'Seitbeuge';
  @override
  String get guide =>
      'Streck einen Arm über den Kopf und neig dich zur anderen Seite.';
  @override
  String get placeHint =>
      'Handy hochkant auf Hüfthöhe, du stehst mit dem Gesicht davor. '
      'Schultern und Hüfte müssen ins Bild.';
  @override
  String get setupHint => 'Schultern und Hüfte ins Bild.';
  @override
  String get angleHint => 'Dreh dich mit dem Gesicht zur Kamera.';
  @override
  String get startHint => 'Arm über den Kopf und langsam zur Seite neigen.';
  @override
  String get switchHint => 'Jetzt zur anderen Seite neigen.';
  @override
  bool get opposite => true;

  @override
  StretchMeasure measure(Pose pose) {
    final t = _trunk(pose);
    final lean = atan2(t.shoulder.x - t.hip.x, t.hip.y - t.shoulder.y) * _deg;
    final bend = lean.abs();
    // Mit dem Rücken zur Kamera ist links und rechts vertauscht.
    final facing = pose.p2(Joint.shoulderL).x >= pose.p2(Joint.shoulderR).x
        ? 1
        : -1;
    return StretchMeasure(
      quality: _seen(pose, const [
        Joint.shoulderL,
        Joint.shoulderR,
        Joint.hipL,
        Joint.hipR,
      ]),
      side: lean * facing > 0 ? BodySide.left : BodySide.right,
      angleOk: pose.yaw < 50,
      enter: bend >= 12 && bend < 75,
      stay: bend >= 8 && bend < 80,
      still: [lean, t.place],
    );
  }
}

class HipFlexor extends Stretch {
  const HipFlexor();

  @override
  String get id => 'lunge';
  @override
  String get name => 'Hüftbeuger';
  @override
  String get guide =>
      'Mach einen großen Ausfallschritt und schieb die Hüfte nach vorn. Das '
      'hintere Knie darf auf den Boden.';
  @override
  String get placeHint =>
      'Handy hochkant auf Kniehöhe, du stehst seitlich davor. Schultern bis '
      'Füße müssen ins Bild.';
  @override
  String get setupHint =>
      'Stell dich seitlich hin, Schultern bis Füße ins Bild.';
  @override
  String get angleHint => 'Dreh dich seitlich zur Kamera.';
  @override
  String get startHint => 'Großer Ausfallschritt, Hüfte nach vorn schieben.';
  @override
  String get switchHint => 'Seite wechseln: das andere Bein nach vorn.';

  /// Von der Seite verwechselt die Erkennung leicht linkes und rechtes Bein.
  @override
  bool get opposite => false;

  @override
  StretchMeasure measure(Pose pose) {
    final t = _trunk(pose);
    ({BodySide side, int ankle, double thigh, double shin}) leg(
      BodySide side,
      int hip,
      int knee,
      int ankle,
    ) {
      final h = pose.p2(hip), k = pose.p2(knee);
      return (
        side: side,
        ankle: ankle,
        thigh: atan2(k.x - h.x, k.y - h.y) * _deg,
        shin: tilt(k, pose.p2(ankle)),
      );
    }

    final l = leg(BodySide.left, Joint.hipL, Joint.kneeL, Joint.ankleL);
    final r = leg(BodySide.right, Joint.hipR, Joint.kneeR, Joint.ankleR);
    // Vorn steht der Unterschenkel aufrecht, egal welches Bein links heißt.
    final (front, back) = l.shin <= r.shin ? (l, r) : (r, l);
    final direction = front.thigh < 0 ? -1 : 1;
    final reach = front.thigh * direction, extend = -back.thigh * direction;
    final lean = tilt(t.shoulder, t.hip);
    return StretchMeasure(
      // Der hintere Fuß darf fehlen, er liegt oft verdeckt am Boden.
      quality: _seen(pose, [
        Joint.hipL,
        Joint.hipR,
        Joint.kneeL,
        Joint.kneeR,
        front.ankle,
      ]),
      side: front.side,
      angleOk: pose.yaw > 30,
      enter: reach >= 35 && extend >= 10 && lean < 35,
      stay: reach >= 28 && extend >= 5 && lean < 45,
      still: [front.thigh, back.thigh, t.place, t.height],
    );
  }
}
