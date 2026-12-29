import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/providers.dart';
import 'features/home/home_screen.dart';
import 'features/raid/raid_link.dart';
import 'features/raid/raid_screen.dart';
import 'features/steps/step_providers.dart';
import 'features/steps/test_steps.dart';
import 'features/training/audio/coach_audio.dart';
import 'features/training/camera/pose_source.dart';
import 'features/training/training_screen.dart';
import 'web/browser_coach_audio.dart';
import 'web/browser_pose_source.dart';
import 'web/browser_raid_socket.dart';
import 'web/browser_save_store.dart';
import 'web/browser_steps.dart';

/// Online-Testversion mit der Kamera des Browsers. Unter `/spiel/` läuft das
/// ganze Spiel mit Testschritten, sonst nur der Kampf.
void main() {
  final store = BrowserSaveStore();
  final steps = BrowserSteps(store);
  final game = Uri.base.pathSegments.contains('spiel');
  // Einladungen führen direkt in den Raid.
  final invite = readRaidCode(Uri.base.queryParameters['raid'] ?? '');
  runApp(
    ProviderScope(
      overrides: [
        saveStoreProvider.overrideWithValue(store),
        stepSourceProvider.overrideWithValue(steps),
        stepLedgerProvider.overrideWithValue(steps),
        testStepsProvider.overrideWithValue(steps.add),
        poseSourceProvider.overrideWithValue(BrowserPoseSource.new),
        raidConnectProvider.overrideWithValue(BrowserRaidSocket.new),
        coachAudioProvider.overrideWithValue(BrowserCoachAudio.new),
      ],
      child: FitnessRpgApp(
        home: invite != null
            ? RaidScreen(invite: invite)
            : game
            ? const HomeScreen()
            : const TrainingScreen(),
      ),
    ),
  );
}
