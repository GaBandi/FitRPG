import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/art.dart';
import '../../core/comic.dart';
import '../../core/gloom_scene.dart';
import '../fire/fire_view.dart';
import '../fitness_test/fitness_test_screen.dart';
import '../gym/gym_screen.dart';
import '../gym/partner_view.dart';
import '../hero/hero_screen.dart';
import '../settings/settings_screen.dart';
import '../steps/step_providers.dart';
import '../steps/steps_card.dart';
import '../steps/test_steps.dart';
import '../stretch/stretch_painters.dart';
import '../stretch/stretch_screen.dart';
import '../training/fight/enemy_art.dart';
import '../training/training_screen.dart';
import '../world/world_controller.dart';
import '../world/world_screen.dart';
import 'test_tools.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _refresh();
        _startTimer();
      },
      onPause: () => _timer?.cancel(),
    );
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  Future<void> _refresh() => ref.read(stepsProvider.notifier).refresh();

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _stretch() async {
    final done = await Navigator.of(context).push(StretchScreen.route());
    if (done != true || !mounted) return;
    await ref.read(worldProvider.notifier).finishStretch();
  }

  void _open(Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final world = ref.watch(worldProvider);
    final addSteps = ref.watch(testStepsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fitness RPG'),
        actions: [
          // In der Online-Testversion gibt es keine Datei zum Sichern.
          if (addSteps == null)
            IconButton(
              tooltip: 'Einstellungen',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => _open(const SettingsScreen()),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (world case AsyncValue(value: final journey?))
              ..._adventure(journey)
            else if (world is AsyncError)
              const Text('Das Abenteuer lässt sich gerade nicht laden.'),
            const SizedBox(height: 16),
            _StretchPanel(onTap: () => unawaited(_stretch())),
            const SizedBox(height: 16),
            const StepsCard(),
            if (addSteps != null) ...[
              const SizedBox(height: 16),
              TestTools((steps) async {
                await addSteps(steps);
                await _refresh();
              }),
            ],
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.fitness_center),
              label: const Text('Freies Training'),
              onPressed: () => _open(const TrainingScreen()),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _adventure(Journey journey) {
    final today = ref.read(worldProvider.notifier).today;
    return [
      ComicPanel(
        padding: EdgeInsets.zero,
        onTap: () => _open(const WorldScreen()),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const GloomScene(),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TripStatus(journey),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    icon: const Icon(Icons.map_outlined),
                    label: Text(
                      journey.trip == null
                          ? 'Ziel auf der Karte wählen'
                          : 'Zur Karte',
                    ),
                    onPressed: () => _open(const WorldScreen()),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      FirePanel(journey, today),
      const SizedBox(height: 16),
      LevelPanel(journey, onTap: () => _open(const HeroScreen())),
      const SizedBox(height: 16),
      _GymPanel(journey, onTap: () => _open(const GymScreen())),
      if (journey.untested.isNotEmpty || journey.offerRetest(today)) ...[
        const SizedBox(height: 16),
        ComicPanel(
          color: ComicColors.amber,
          onTap: () => _open(const FitnessTestScreen()),
          child: Row(
            children: [
              const Art('test', size: 48, icon: Icons.speed),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  journey.untested.isNotEmpty
                      ? 'Mach den Einstiegstest, dann passen die Gegner zu dir.'
                      : journey.content.label('messages', 'retestOffer'),
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ],
      WaitingList(journey),
    ];
  }
}

/// Kurzer Blick ins Gym: wer mitkommt oder wie viele schon eingezogen sind.
class _GymPanel extends StatelessWidget {
  const _GymPanel(this.journey, {required this.onTap});

  final Journey journey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final partner = journey.partner;
    final all = journey.content.enemies.values.where((e) => e.canBefriend);
    return ComicPanel(
      color: ComicColors.violet,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          SizedBox.square(
            dimension: 56,
            child: partner == null
                ? const Art('gym', icon: Icons.fitness_center)
                : EnemyArt(partner),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Dein Gym', style: Theme.of(context).textTheme.titleLarge),
                Text(
                  partner == null
                      ? '${journey.friends.length} von ${all.length} Monstern '
                            'eingezogen'
                      : '${journey.content.name('enemies', partner)} begleitet '
                            'dich: ${partnerBonus(journey, partner)}',
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

/// Dehnen geht jederzeit. Gold gibt es nur am Rastplatz, damit es sich nicht
/// beliebig oft sammeln lässt.
class _StretchPanel extends StatelessWidget {
  const _StretchPanel({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ComicPanel(
    padding: const EdgeInsets.all(12),
    onTap: onTap,
    child: Row(
      children: [
        const SizedBox.square(
          dimension: 56,
          child: CustomPaint(painter: StretchFigure('sidebend')),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Dehnen', style: Theme.of(context).textTheme.titleLarge),
              const Text('Seitbeuge und Hüftbeuger, etwa eine Minute'),
            ],
          ),
        ),
        const Icon(Icons.chevron_right),
      ],
    ),
  );
}
