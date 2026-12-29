import 'dart:js_interop';

import '../features/training/audio/coach_audio.dart';
import 'browser_bridge.dart';

/// Ton und Stimme über den Browser.
class BrowserCoachAudio implements CoachAudio {
  @override
  Future<void> start() async => bridge.begin();

  @override
  void follow(double depth, {required bool active}) =>
      bridge.follow(depth, active);

  @override
  void play(Cue cue) => bridge.play(
    [
      for (final (frequency, start, duration) in cue.notes) ...[
        frequency.toJS,
        start.toJS,
        duration.toJS,
      ],
    ].toJS,
  );

  @override
  void say(String text) => bridge.say(text);

  @override
  Future<void> stop() async => bridge.end();
}
