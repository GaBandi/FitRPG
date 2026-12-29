import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';

import '../features/training/camera/pose_source.dart';
import '../features/training/motion/pose.dart';
import 'browser_bridge.dart';

/// Kamera und Pose-Erkennung im Browser.
class BrowserPoseSource implements PoseSource {
  BrowserPoseSource() {
    if (!_registered) {
      _registered = true;
      ui_web.platformViewRegistry.registerViewFactory(
        _viewType,
        (_) => bridge.view,
      );
    }
  }

  static const _viewType = 'kampf-video';
  static bool _registered = false;

  final _frames = StreamController<PoseFrame>.broadcast();

  @override
  List<PoseCamera> get cameras => const [
    (id: 'front', label: 'Frontkamera'),
    (id: 'wide', label: 'Weitwinkel hinten'),
    (id: 'back', label: 'Kamera hinten'),
  ];

  @override
  String? cameraId;

  @override
  double aspect = 3 / 4;

  @override
  Stream<PoseFrame> get frames => _frames.stream;

  @override
  void turn(int degrees) => bridge.turn(degrees);

  @override
  Widget buildPreview() => const HtmlElementView(viewType: _viewType);

  @override
  Future<void> open({String? cameraId}) async {
    final kind = cameras.any((c) => c.id == cameraId) ? cameraId! : 'front';
    this.cameraId = kind;
    try {
      await bridge.open(kind, _onFrame.toJS, _onError.toJS).toDart;
    } catch (e) {
      debugPrint('Kamera: $e');
      final text = '$e';
      if (text.contains('NotAllowedError')) {
        throw const PoseSourceException(
          'Die Kamera ist nicht freigegeben. Erlaube sie im Browser und '
          'versuch es noch einmal.',
          permissionDenied: true,
        );
      }
      if (text.contains('NotReadableError')) {
        throw const PoseSourceException(
          'Eine andere App benutzt gerade die Kamera. Schließ sie zuerst.',
        );
      }
      throw const PoseSourceException(
        'Kamera oder Erkennung ließen sich nicht starten. Lade die Seite neu.',
      );
    }
  }

  void _onFrame(double ms, double aspect, JSFloat64Array? points) {
    if (_frames.isClosed) return;
    this.aspect = aspect;
    if (points == null) {
      _frames.add(PoseFrame(ms, null));
      return;
    }
    final v = points.toDart;
    const world = Joint.count * 4;
    _frames.add(
      PoseFrame(
        ms,
        Pose(
          image: [
            for (var i = 0; i < world; i += 4)
              PosePoint(v[i], v[i + 1], v[i + 2], v[i + 3]),
          ],
          world: [
            for (var i = world; i < v.length; i += 3)
              PosePoint(v[i], v[i + 1], v[i + 2]),
          ],
          aspect: aspect,
        ),
      ),
    );
  }

  void _onError() {
    if (_frames.isClosed) return;
    _frames.addError(
      const PoseSourceException('Die Erkennung ist abgebrochen.'),
    );
  }

  @override
  Future<void> close() async {
    bridge.close();
    await _frames.close();
  }
}
