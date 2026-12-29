import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/providers.dart';
import 'features/training/audio/coach_audio.dart';
import 'features/training/camera/pose_source.dart';
import 'features/training/training_screen.dart';
import 'web/browser_coach_audio.dart';
import 'web/browser_pose_source.dart';
import 'web/browser_save_store.dart';

/// Online-Testversion: nur der Kampf, mit der Kamera des Browsers.
void main() => runApp(
  ProviderScope(
    overrides: [
      saveStoreProvider.overrideWithValue(BrowserSaveStore()),
      poseSourceProvider.overrideWithValue(BrowserPoseSource.new),
      coachAudioProvider.overrideWithValue(BrowserCoachAudio.new),
    ],
    child: const FitnessRpgApp(home: TrainingScreen()),
  ),
);
