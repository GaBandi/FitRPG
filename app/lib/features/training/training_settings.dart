import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/save_store.dart';
import 'motion/exercise.dart';

/// Einstufung, bis es den Einstiegstest gibt. [share] ist der Anteil der
/// Rundenzeit, den jemand in kontrollierter Bewegung schafft.
enum Intensity {
  easy('Locker', 0.5),
  normal('Normal', 0.75),
  hard('Fordernd', 1.0);

  const Intensity(this.label, this.share);

  final String label;
  final double share;
}

class TrainingSettings {
  const TrainingSettings({
    this.intensity = Intensity.normal,
    this.exercise = const Squat(),
    this.cameraId,
  });

  final Intensity intensity;
  final Exercise exercise;
  final String? cameraId;
}

class TrainingSettingsController extends AsyncNotifier<TrainingSettings> {
  static const _area = 'training';

  @override
  Future<TrainingSettings> build() async {
    final data = (await ref.watch(saveStoreProvider).read(_area))?.data ?? {};
    return TrainingSettings(
      intensity:
          Intensity.values.asNameMap()[data['intensity']] ?? Intensity.normal,
      exercise: exercises.firstWhere(
        (e) => e.id == data['exercise'],
        orElse: () => const Squat(),
      ),
      cameraId: data['camera'] as String?,
    );
  }

  Future<void> save({
    Intensity? intensity,
    Exercise? exercise,
    String? cameraId,
  }) async {
    final old = await future;
    final next = TrainingSettings(
      intensity: intensity ?? old.intensity,
      exercise: exercise ?? old.exercise,
      cameraId: cameraId ?? old.cameraId,
    );
    state = AsyncData(next);
    await ref
        .read(saveStoreProvider)
        .write(
          _area,
          SaveDocument(
            version: 1,
            data: {
              'intensity': next.intensity.name,
              'exercise': next.exercise.id,
              'camera': next.cameraId,
            },
          ),
        );
  }
}

final trainingSettingsProvider =
    AsyncNotifierProvider.autoDispose<
      TrainingSettingsController,
      TrainingSettings
    >(TrainingSettingsController.new);
