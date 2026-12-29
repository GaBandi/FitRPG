import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../motion/pose.dart';
import 'camera_pose_source.dart';

/// Liefert Kamerabild und erkannten Körper. Der Kampf kennt nur diese
/// Schnittstelle, Tests setzen einen künstlichen Körper ein.
abstract class PoseSource {
  /// Öffnet Kamera und Erkennung. Wirft [PoseSourceException].
  Future<void> open({String? cameraId});

  /// Ein Eintrag je ausgewertetem Bild, mit steigender Zeit.
  Stream<PoseFrame> get frames;

  /// Verfügbare Kameras, die aktive steht in [cameraId].
  List<PoseCamera> get cameras;
  String? get cameraId;

  /// Breite durch Höhe des aufrechten Bilds.
  double get aspect;

  /// Um wie viel Grad die Oberfläche im Uhrzeigersinn gedreht ist: 0 hochkant,
  /// 90 oder 270 quer. Bild, Bildpunkte und [aspect] drehen sich mit.
  void turn(int degrees);

  /// Live-Bild, deckungsgleich mit den Bildpunkten aus [frames].
  Widget buildPreview();

  Future<void> close();
}

typedef PoseCamera = ({String id, String label});

class PoseSourceException implements Exception {
  const PoseSourceException(this.message, {this.permissionDenied = false});

  /// Für den Spieler, auf Deutsch.
  final String message;
  final bool permissionDenied;

  @override
  String toString() => 'PoseSourceException: $message';
}

final poseSourceProvider = Provider<PoseSource Function()>(
  (ref) => CameraPoseSource.new,
);
