import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart';

import '../motion/pose.dart';
import 'pose_source.dart';
import 'rotate_pixels.dart';

/// Kamera des iPhones mit Googles Pose-Erkennung, alles auf dem Gerät.
///
/// iOS liefert die Bilder schon aufrecht und bei der Frontkamera gespiegelt,
/// genau wie die Vorschau. Die Körperpunkte passen deshalb ohne Umrechnung.
class CameraPoseSource implements PoseSource {
  static const _model = 'assets/pose/pose_landmarker_full.task';

  final _frames = StreamController<PoseFrame>.broadcast();
  final _clock = Stopwatch()..start();
  List<CameraDescription> _found = [];
  CameraController? _camera;
  PoseLandmarker? _landmarker;
  int _lastMs = -1;
  bool _closed = false;
  int _imageTurn = 0;

  @override
  Stream<PoseFrame> get frames => _frames.stream;

  @override
  String? get cameraId => _camera?.description.name;

  @override
  List<PoseCamera> get cameras => [
    for (final c in _found) (id: c.name, label: _label(c)),
  ];

  @override
  double get aspect {
    final wide = _camera?.value.aspectRatio ?? 4 / 3;
    return _imageTurn == 0 ? 1 / wide : wide;
  }

  // Die Kamera liefert weiter Hochkantbilder. Dreht sich die Oberfläche, dreht
  // sich das Bild genau entgegengesetzt.
  @override
  void turn(int degrees) => _imageTurn = (360 - degrees) % 360;

  @override
  Widget buildPreview() => RotatedBox(
    quarterTurns: _imageTurn ~/ 90,
    child: _camera!.buildPreview(),
  );

  @override
  Future<void> open({String? cameraId}) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      throw const PoseSourceException(
        'Der Kampf läuft bisher nur auf dem iPhone.',
      );
    }
    try {
      if (_found.isEmpty) _found = _usable(await availableCameras());
      if (_found.isEmpty) {
        throw const PoseSourceException('Keine Kamera gefunden.');
      }
      final chosen = _found.firstWhere(
        (c) => c.name == cameraId,
        orElse: () => _found.first,
      );
      final previous = _camera;
      _camera = null;
      await previous?.dispose();
      final camera = CameraController(
        chosen,
        // 4:3 nutzt den ganzen Sensor, 16:9 schneidet Ränder ab.
        ResolutionPreset.medium,
        enableAudio: false,
        fps: 30,
        imageFormatGroup: ImageFormatGroup.bgra8888,
      );
      await camera.initialize();
      await camera.lockCaptureOrientation(DeviceOrientation.portraitUp);
      _landmarker ??= await _createLandmarker();
      if (_closed) {
        await camera.dispose();
        await _landmarker?.dispose();
        return;
      }
      _camera = camera;
      await camera.startImageStream(_detect);
    } on PoseSourceException {
      rethrow;
    } on CameraException catch (e) {
      debugPrint('Kamera: $e');
      throw e.code.startsWith('CameraAccess')
          ? const PoseSourceException(
              'Die Kamera ist nicht freigegeben. Erlaube sie in den '
              'iPhone-Einstellungen unter Fitness RPG.',
              permissionDenied: true,
            )
          : const PoseSourceException('Die Kamera lässt sich nicht öffnen.');
    } on Exception catch (e) {
      debugPrint('Erkennung: $e');
      throw const PoseSourceException(
        'Die Erkennung ließ sich nicht starten. Schließ die App und versuch '
        'es noch einmal.',
      );
    }
  }

  /// Front zuerst, damit man sich selbst sieht. Danach Weitwinkel, der auch in
  /// kleinen Räumen reicht. Tele hilft hier nie.
  static List<CameraDescription> _usable(List<CameraDescription> all) {
    int rank(CameraDescription c) =>
        c.lensDirection == CameraLensDirection.front
        ? 0
        : c.lensType == CameraLensType.ultraWide
        ? 1
        : 2;
    return all.where((c) => c.lensType != CameraLensType.telephoto).toList()
      ..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  static String _label(CameraDescription c) =>
      c.lensDirection == CameraLensDirection.front
      ? 'Frontkamera'
      : c.lensType == CameraLensType.ultraWide
      ? 'Weitwinkel hinten'
      : 'Kamera hinten';

  Future<PoseLandmarker> _createLandmarker() async {
    final ByteData model;
    try {
      model = await rootBundle.load(_model);
    } on FlutterError {
      throw const PoseSourceException(
        'In dieser App-Version fehlt das Modell für die Erkennung.',
      );
    }
    Future<PoseLandmarker> create(Delegate delegate) => PoseLandmarker.create(
      PoseLandmarkerOptions(
        modelBytes: model.buffer.asUint8List(
          model.offsetInBytes,
          model.lengthInBytes,
        ),
        runningMode: RunningMode.liveStream,
        delegate: delegate,
      ),
    );
    final support = await queryPoseLandmarkerCapabilities();
    PoseLandmarker landmarker;
    if (support.supportedDelegates.contains(Delegate.gpu)) {
      try {
        landmarker = await create(Delegate.gpu);
      } on TaskException catch (e) {
        debugPrint('GPU nicht nutzbar, nehme den Prozessor: $e');
        landmarker = await create(Delegate.cpu);
      }
    } else {
      landmarker = await create(Delegate.cpu);
    }
    landmarker.results.listen(
      (r) {
        if (!_frames.isClosed) _frames.add(_toFrame(r));
      },
      onError: (Object e) {
        debugPrint('Erkennung abgebrochen: $e');
        if (!_frames.isClosed) {
          _frames.addError(
            const PoseSourceException('Die Erkennung ist abgebrochen.'),
          );
        }
      },
    );
    return landmarker;
  }

  void _detect(CameraImage image) {
    if (_closed) return;
    // MediaPipe verlangt streng steigende Zeitstempel.
    final now = _clock.elapsedMilliseconds;
    _lastMs = now > _lastMs ? now : _lastMs + 1;
    final plane = image.planes.single, turn = _imageTurn;
    _landmarker?.detectAsync(
      VisionImage.deferred(
        () => turn == 0
            ? VisionImage.fromPixels(
                pixels: plane.bytes,
                width: image.width,
                height: image.height,
                bytesPerRow: plane.bytesPerRow,
                format: VisionPixelFormat.bgra,
              )
            // Die Drehung der Erkennung selbst liefert ungenaue Punkte.
            : VisionImage.fromPixels(
                pixels: rotatePixels(
                  plane.bytes,
                  width: image.width,
                  height: image.height,
                  bytesPerRow: plane.bytesPerRow,
                  degrees: turn,
                ),
                width: image.height,
                height: image.width,
                format: VisionPixelFormat.bgra,
              ),
      ),
      timestampMilliseconds: _lastMs,
    );
  }

  static PoseFrame _toFrame(PoseLandmarkerResult r) {
    final ms = r.timestampMilliseconds!.toDouble();
    if (r.poseLandmarks.isEmpty) return PoseFrame(ms, null);
    return PoseFrame(
      ms,
      Pose(
        image: [
          for (final p in r.poseLandmarks.first)
            PosePoint(p.x, p.y, p.z, p.visibility ?? 1),
        ],
        world: [
          for (final p in r.poseWorldLandmarks.first) PosePoint(p.x, p.y, p.z),
        ],
        aspect: r.imageWidth / r.imageHeight,
      ),
    );
  }

  @override
  Future<void> close() async {
    _closed = true;
    final camera = _camera;
    _camera = null;
    await camera?.dispose();
    await _landmarker?.dispose();
    await _frames.close();
  }
}
