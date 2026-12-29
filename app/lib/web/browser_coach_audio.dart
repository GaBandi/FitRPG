import 'dart:js_interop';

import '../features/training/audio/coach_audio.dart';
import '../features/training/audio/tones.dart';
import 'browser_bridge.dart';

/// Ton und Stimme über den Browser.
class BrowserCoachAudio implements CoachAudio {
  ToneSet _set = ToneSet.off;
  bool _stopped = false;

  @override
  Future<void> start(ToneSet set) async {
    if (_stopped) return;
    _set = set;
    bridge.begin();
    if (set == ToneSet.off) return;
    for (final cue in Cue.values) {
      // Zwischendurch Luft lassen, damit die Oberfläche nicht stockt.
      await Future<void>.delayed(Duration.zero);
      if (_stopped) return;
      bridge.load(cue.name, cue.render(set).toJS);
    }
  }

  @override
  void follow(double depth, {required bool active}) =>
      bridge.follow(depth, active && _set != ToneSet.off);

  @override
  void play(Cue cue) {
    if (_set != ToneSet.off) bridge.play(cue.name);
  }

  @override
  void say(String text) => bridge.say(text);

  @override
  Future<void> stop() async {
    _stopped = true;
    bridge.end();
  }
}
