import 'dart:math';

import 'pose.dart';

/// Findet heraus, wie das Handy liegt. In der Stützposition zeigen gestreckte
/// Arme immer zum Boden.
///
/// Entspricht `prototype/view.js`, nur sind die Bildpunkte hier schon so
/// gespiegelt wie die Anzeige.
class PhoneTurnFinder {
  static const _neededMs = 900.0;

  int? _missing;
  double _sum = 0, _last = 0;

  /// Neue Lage der Oberfläche in Grad, falls [ui] sicher falsch ist.
  int? onFrame(PoseFrame frame, int ui) {
    final pose = frame.pose;
    final missing = pose == null ? null : missingTurn(pose);
    if (missing == 0) _missing = null;
    if (missing == null || missing == 0) return null;
    // Zeit sammeln statt am Stück verlangen: Gestreckt sind die Arme oft nur
    // kurz.
    if (missing != _missing || frame.ms - _last > 3000) {
      _missing = missing;
      _sum = 0;
      _last = frame.ms;
    }
    _sum += min(250, frame.ms - _last);
    _last = frame.ms;
    if (_sum < _neededMs) return null;
    _missing = null;
    final next = (ui - missing) % 360;
    // Kopfüber steht kein Handy.
    return next == 180 ? null : next;
  }

  /// Wie weit das Bild im Uhrzeigersinn gedreht werden muss, damit die Arme
  /// nach unten zeigen. Null, wenn sie nichts Klares verraten.
  static int? missingTurn(Pose pose) {
    int? found;
    for (final (s, e, w) in const [
      (Joint.shoulderL, Joint.elbowL, Joint.wristL),
      (Joint.shoulderR, Joint.elbowR, Joint.wristR),
    ]) {
      if ([s, e, w].any((i) => pose.image[i].visibility <= 0.6)) continue;
      Point<double> at(int i) => Point(pose.p2(i).x, pose.p2(i).y);
      final arm = at(w) - at(s), length = arm.magnitude;
      final straight = at(s).distanceTo(at(e)) + at(e).distanceTo(at(w));
      if (length < 0.12 || length < 0.9 * straight) return null;
      if (max(arm.x.abs(), arm.y.abs()) < 0.85 * length) return null;
      final turn = arm.y.abs() > arm.x.abs()
          ? (arm.y > 0 ? 0 : 180)
          : (arm.x > 0 ? 90 : 270);
      if (found != null && found != turn) return null;
      found = turn;
    }
    return found;
  }
}
