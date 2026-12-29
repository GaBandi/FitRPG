import 'dart:js_interop';

import 'package:web/web.dart';

/// Gegenstück zu `web/kampf.js`.
@JS('kampf')
external Bridge get bridge;

extension type Bridge(JSObject _) implements JSObject {
  external HTMLElement get view;
  external JSPromise<JSAny?> open(
    String kind,
    JSFunction onFrame,
    JSFunction onError,
  );
  external void turn(int degrees);
  external void close();
  external void begin();
  external void end();
  external void follow(double depth, bool on);
  external void load(String name, JSFloat32Array samples);
  external void play(String name);
  external void say(String text);
}
