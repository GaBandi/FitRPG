import 'dart:async';

import 'package:fitness_rpg/features/training/audio/coach_audio.dart';
import 'package:fitness_rpg/features/training/audio/tones.dart';
import 'package:fitness_rpg/features/training/camera/pose_source.dart';
import 'package:fitness_rpg/features/training/motion/pose.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'demo_body.dart';

class FakePoseSource implements PoseSource {
  PoseSourceException? failure;
  bool closed = false;
  double ms = 0;
  final _frames = StreamController<PoseFrame>.broadcast(sync: true);

  void show(Pose? pose) {
    ms += 1000 / 30;
    _frames.add(PoseFrame(ms, pose));
  }

  int degrees = 0;

  @override
  double get aspect => degrees == 0 ? 3 / 4 : 4 / 3;
  @override
  void turn(int degrees) => this.degrees = degrees;
  @override
  String? cameraId = 'front';
  @override
  List<PoseCamera> get cameras => [
    (id: 'front', label: 'Frontkamera'),
    (id: 'wide', label: 'Weitwinkel hinten'),
  ];
  @override
  Stream<PoseFrame> get frames => _frames.stream;
  @override
  Widget buildPreview() => const ColoredBox(color: Color(0xFF50605A));
  @override
  Future<void> open({String? cameraId}) async {
    if (failure case final failure?) throw failure;
    this.cameraId = cameraId ?? this.cameraId;
  }

  @override
  Future<void> close() async => closed = true;
}

class FakeAudio implements CoachAudio {
  final said = <String>[];
  final played = <Cue>[];
  double? tone;
  ToneSet? tones;
  bool stopped = false;

  @override
  Future<void> start(ToneSet set) async => tones = set;
  @override
  void follow(double depth, {required bool active}) =>
      tone = active ? depth : null;
  @override
  void play(Cue cue) => played.add(cue);
  @override
  void say(String text) => said.add(text);
  @override
  Future<void> stop() async => stopped = true;
}

/// Bewegt den künstlichen Körper vor der falschen Kamera.
extension Moves on FakePoseSource {
  Future<void> stand(WidgetTester tester, double seconds) async {
    for (var i = 0; i < seconds * 30; i++) {
      show(squatPose(standing));
    }
    await tester.pump();
  }

  Future<void> squat(WidgetTester tester, double seconds) async {
    for (var i = 0; i <= seconds * 30; i++) {
      show(squatPose(squatBend(i / 30, seconds)));
    }
    await stand(tester, 0.3);
  }

  Future<void> plank(WidgetTester tester, double seconds) async {
    for (var i = 0; i < seconds * 30; i++) {
      show(pushupPose(stretched));
    }
    await tester.pump();
  }

  Future<void> lie(WidgetTester tester, double seconds) async {
    for (var i = 0; i < seconds * 30; i++) {
      show(situpPose(lying));
    }
    await tester.pump();
  }

  Future<void> situp(
    WidgetTester tester,
    double seconds, {
    double peak = 15,
  }) async {
    for (var i = 0; i <= seconds * 30; i++) {
      show(situpPose(situpLean(i / 30, seconds, peak: peak)));
    }
    await lie(tester, 0.3);
  }

  Future<void> pushup(WidgetTester tester, double seconds) async {
    for (var i = 0; i <= seconds * 30; i++) {
      show(pushupPose(squatBend(i / 30, seconds)));
    }
    await plank(tester, 0.3);
  }
}
