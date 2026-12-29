import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/art.dart';
import '../../core/comic.dart';
import '../../core/shield.dart';
import '../fire/fire_view.dart';
import '../fitness_test/fitness_test_screen.dart';
import '../gym/gym_screen.dart';
import '../gym/partner_view.dart';
import '../hero/hero_screen.dart';
import '../settings/settings_screen.dart';
import '../steps/step_providers.dart';
import '../steps/step_source.dart';
import '../steps/steps_card.dart';
import '../steps/test_steps.dart';
import '../story/story_view.dart';
import '../stretch/stretch_painters.dart';
import '../stretch/stretch_screen.dart';
import '../training/fight/enemy_art.dart';
import '../training/training_screen.dart';
import '../world/stops.dart';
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

  int _tab = 0;

  Future<void> _stretch() async {
    final done = await Navigator.of(context).push(StretchScreen.route());
    if (done != true || !mounted) return;
    await ref.read(worldProvider.notifier).finishStretch();
  }

  void _open(Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  void _show(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _tab == 0,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _show(0);
    },
    child: Scaffold(
      body: switch (_tab) {
        1 => const WorldScreen(),
        2 => const GymScreen(),
        3 => const HeroScreen(),
        _ => _castle(),
      },
      bottomNavigationBar: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _show,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.castle), label: 'Burg'),
            NavigationDestination(icon: Icon(Icons.map), label: 'Karte'),
            NavigationDestination(
              icon: Icon(Icons.fitness_center),
              label: 'Gym',
            ),
            NavigationDestination(icon: Icon(Icons.shield), label: 'Held'),
          ],
        ),
      ),
    ),
  );

  Widget _castle() {
    final world = ref.watch(worldProvider);
    final addSteps = ref.watch(testStepsProvider);
    final journey = world.value;
    final steps = ref.watch(stepsProvider);
    // Fehlt die Erlaubnis oder klemmt etwas, gehört das nach oben.
    final trouble =
        steps.hasError ||
        switch (steps.value) {
          final state? =>
            state.access != StepAccess.granted ||
                state.syncFailed ||
                state.gap != null,
          null => false,
        };
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          key: const PageStorageKey('burg'),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            _Header(
              journey,
              // In der Online-Testversion gibt es keine Datei zum Sichern.
              onSettings: addSteps == null
                  ? () => _open(const SettingsScreen())
                  : null,
            ),
            const SizedBox(height: 14),
            Center(child: _Today(journey, onTap: () => _show(1))),
            const SizedBox(height: 14),
            if (trouble) ...[const StepsCard(), const SizedBox(height: 12)],
            if (journey != null)
              ..._adventure(journey)
            else if (world is AsyncError)
              const Text('Das Abenteuer lässt sich gerade nicht laden.'),
            const SizedBox(height: 12),
            _StretchPanel(onTap: () => unawaited(_stretch())),
            if (!trouble) ...[const SizedBox(height: 12), const StepsCard()],
            if (addSteps != null) ...[
              const SizedBox(height: 12),
              TestTools((steps) async {
                await addSteps(steps);
                await _refresh();
              }),
            ],
            const SizedBox(height: 12),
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
      if (journey.trip == null)
        FilledButton.icon(
          icon: const Icon(Icons.map),
          label: const Text('Ziel auf der Karte wählen'),
          onPressed: () => _show(1),
        ),
      const SizedBox(height: 12),
      StagePanel(journey),
      WaitingList(journey),
      if (journey.untested.isNotEmpty || journey.offerRetest(today)) ...[
        const SizedBox(height: 12),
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
      const SizedBox(height: 12),
      FirePanel(journey, today),
      const SizedBox(height: 12),
      LevelPanel(journey, onTap: () => _show(3)),
      const SizedBox(height: 12),
      _GymPanel(journey, onTap: () => _show(2)),
    ];
  }
}

/// Wohin es geht und wie viel Gold da ist.
class _Header extends StatelessWidget {
  const _Header(this.journey, {this.onSettings});

  final Journey? journey;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final journey = this.journey;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow(
                journey == null
                    ? 'Willkommen'
                    : journey.target == null
                    ? 'Du bist hier'
                    : 'Unterwegs nach',
              ),
              Text(
                journey == null
                    ? 'Fitness RPG'
                    : journey.content.name(
                        'places',
                        journey.target ?? journey.place,
                      ),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ],
          ),
        ),
        if (journey != null)
          Semantics(
            label: '${journey.gold} Gold',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
              decoration: BoxDecoration(
                color: ComicColors.card,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(
                children: [
                  const Art('item_gluecksmuenze', size: 26, icon: Icons.paid),
                  const SizedBox(width: 6),
                  Text(
                    '${journey.gold}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          ),
        if (onSettings != null)
          IconButton(
            tooltip: 'Einstellungen',
            icon: const Icon(Icons.settings),
            onPressed: onSettings,
          ),
      ],
    );
  }
}

/// Die Schritte von heute im Rundschild, der Ring zeigt den Weg zum Ziel.
class _Today extends ConsumerWidget {
  const _Today(this.journey, {required this.onTap});

  final Journey? journey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final steps = ref.watch(stepsProvider).value;
    final counts = steps?.access == StepAccess.granted;
    final journey = this.journey;
    final goal = switch (journey) {
      null => null,
      Journey(target: _?) =>
        'noch ${formatSteps(journey.stepsToTarget)} bis zum Ziel',
      Journey(:final bank) when bank >= 1 =>
        '${formatSteps(bank.floor())} Schritte im Vorrat',
      _ => null,
    };
    return Column(
      children: [
        GestureDetector(
          onTap: onTap,
          child: ShieldRing(
            progress: journey?.target == null ? 0 : journey!.tripProgress,
            child: Column(
              children: [
                Text(
                  counts ? formatSteps(steps!.today) : '–',
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontFamily: displayFont,
                    fontSize: 74,
                    height: 1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Eyebrow('Schritte heute'),
              ],
            ),
          ),
        ),
        if (goal != null) ...[
          const SizedBox(height: 10),
          Text(
            goal,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ComicColors.ember,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        if (journey != null) DetourLine(journey),
      ],
    );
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
