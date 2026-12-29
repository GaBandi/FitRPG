import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/providers.dart';
import 'features/home/home_screen.dart';
import 'features/steps/step_providers.dart';
import 'features/steps/test_steps.dart';
import 'features/training/audio/coach_audio.dart';
import 'features/training/camera/pose_source.dart';
import 'features/training/training_screen.dart';
import 'web/browser_coach_audio.dart';
import 'web/browser_pose_source.dart';
import 'web/browser_save_store.dart';
import 'web/browser_steps.dart';

/// Online-Testversion mit der Kamera des Browsers. Unter `/spiel/` läuft das
/// ganze Spiel mit Testschritten, sonst nur der Kampf.
void main() {
  final store = BrowserSaveStore();
  final steps = BrowserSteps(store);
  final game = Uri.base.pathSegments.contains('spiel');
  runApp(
    ProviderScope(
      overrides: [
        saveStoreProvider.overrideWithValue(store),
        stepSourceProvider.overrideWithValue(steps),
        stepLedgerProvider.overrideWithValue(steps),
        testStepsProvider.overrideWithValue(steps.add),
        poseSourceProvider.overrideWithValue(BrowserPoseSource.new),
        coachAudioProvider.overrideWithValue(BrowserCoachAudio.new),
      ],
      child: FitnessRpgApp(
        home: game ? const HomeScreen() : const TrainingScreen(),
      ),
    ),
  );
}
