import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/art.dart';
import '../../core/comic.dart';
import '../hero/item_view.dart';
import '../steps/steps_card.dart';
import '../stretch/stretch_screen.dart';
import '../training/fight/enemy_art.dart';
import 'world_controller.dart';

/// Ein Ereignis, das auf eine Antwort wartet.
class StopPanel extends ConsumerWidget {
  const StopPanel(this.journey, this.stop, {super.key});

  final Journey journey;
  final Stop stop;

  WorldContent get _content => journey.content;
  Json get _data => journey.encounterData(stop.encounter);

  /// Manche Begegnungen übernimmt ein Freund aus dem Gym, sobald es einen gibt.
  String? get _friend {
    final friends = journey.friends;
    if (_data['friend'] != true || friends.isEmpty) return null;
    return friends[stop.key.length % friends.length].id;
  }

  String get _name => switch (_friend) {
    final id? => '${_content.name('enemies', id)} winkt dir zu',
    null => _content.name('encounters', stop.encounter),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (art, kind, action) = switch (_data['type']) {
      'choice' => ('choice', 'Entscheidung', _choose),
      'rest' => ('rest', 'Rastplatz', _rest),
      _ => ('meeting', 'Begegnung', _talk),
    };
    return ComicPanel(
      color: ComicColors.moss,
      padding: const EdgeInsets.all(12),
      onTap: () => unawaited(action(context, ref)),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 56,
            child: switch (_friend) {
              final id? => EnemyArt(id),
              null => Art(art),
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_name, style: Theme.of(context).textTheme.titleMedium),
                Text(kind),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }

  Future<T?> _sheet<T>(BuildContext context, List<Widget> actions) =>
      showModalBottomSheet<T>(
        context: context,
        backgroundColor: ComicColors.paper,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_friend case final id?)
                  SizedBox(height: 120, child: EnemyArt(id)),
                Text(_name, style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 4),
                Text(_content.text('encounters', stop.encounter)),
                const SizedBox(height: 16),
                ...actions,
              ],
            ),
          ),
        ),
      );

  Future<void> _choose(BuildContext context, WidgetRef ref) async {
    final names =
        (_content.texts['encounters'] as Json)[stop.encounter] as Json;
    final option = await _sheet<String>(context, [
      for (final o in journey.options(stop.encounter))
        Builder(
          builder: (context) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ComicPanel(
              onTap: () => Navigator.pop(context, o['id'] as String),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    names[o['id']] as String,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if (o['bonusSteps'] case final int steps)
                    IconLine(
                      Icons.fast_forward,
                      'Spart ${formatSteps(steps)} Schritte',
                    ),
                  if (o['detourSteps'] case final int steps)
                    IconLine(
                      Icons.directions_walk,
                      '${formatSteps(steps)} Schritte Umweg',
                    ),
                  if (o['enemy'] case final String enemy)
                    IconLine(
                      Icons.sports_martial_arts,
                      'Kampf gegen ${_content.name('enemies', enemy)}',
                    ),
                  if (o['chest'] != null)
                    const IconLine(Icons.inventory_2, 'Eine Truhe am Ende'),
                  if (o['clue'] == true)
                    const IconLine(Icons.search, 'Ein Hinweis auf den Boss'),
                ],
              ),
            ),
          ),
        ),
    ]);
    if (option == null) return;
    await ref.read(worldProvider.notifier).choose(stop.key, option);
  }

  Future<void> _talk(BuildContext context, WidgetRef ref) async {
    final done = await _sheet<bool>(context, [
      Builder(
        builder: (context) => FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Danke für den Tipp!'),
        ),
      ),
    ]);
    if (done != true || !context.mounted) return;
    await _finish(context, ref, 'Ein kleines Geschenk');
  }

  Future<void> _rest(BuildContext context, WidgetRef ref) async {
    final choice = await _sheet<_Rest>(context, [
      const Text(
        'Dehn dich vor der Kamera, je Seite 20 Sekunden. Oder lockere dich '
        '${RestScreen.total} Sekunden ohne Kamera auf. Beides ist freiwillig '
        'und bringt gleich viel Gold.',
      ),
      const SizedBox(height: 16),
      Builder(
        builder: (context) => FilledButton(
          onPressed: () => Navigator.pop(context, _Rest.stretch),
          child: const Text('Dehnen'),
        ),
      ),
      const SizedBox(height: 8),
      Builder(
        builder: (context) => OutlinedButton(
          onPressed: () => Navigator.pop(context, _Rest.loosen),
          child: const Text('Ohne Kamera auflockern'),
        ),
      ),
      const SizedBox(height: 8),
      Builder(
        builder: (context) => OutlinedButton(
          onPressed: () => Navigator.pop(context, _Rest.skip),
          child: const Text('Ohne Pause weitergehen'),
        ),
      ),
    ]);
    if (choice == null || !context.mounted) return;
    if (choice == _Rest.skip) {
      return ref.read(worldProvider.notifier).skipStop(stop.key);
    }
    final done = await Navigator.of(context).push<bool>(
      choice == _Rest.stretch
          ? StretchScreen.route()
          : MaterialPageRoute(builder: (_) => RestScreen(_name)),
    );
    if (done != true || !context.mounted) return;
    if (choice == _Rest.stretch) {
      await ref.read(worldProvider.notifier).finishStretch();
      if (!context.mounted) return;
    }
    await _finish(context, ref, 'Gut erholt');
  }

  Future<void> _finish(
    BuildContext context,
    WidgetRef ref,
    String title,
  ) async {
    // Nach dem Abschluss gibt es dieses Schild nicht mehr.
    final navigator = Navigator.of(context);
    final reward = await ref.read(worldProvider.notifier).finishStop(stop.key);
    if (!navigator.mounted) return;
    await showReward(navigator.context, _content, title, reward);
  }
}

enum _Rest { stretch, loosen, skip }

/// Kurze Lockerung mit Uhr für alle, die gerade keine Kamera nutzen wollen.
class RestScreen extends StatefulWidget {
  const RestScreen(this.title, {super.key});

  final String title;

  static const seconds = 15, total = 45;
  static const moves = [
    (Icons.refresh, 'Schultern kreisen', 'Große, langsame Kreise nach hinten.'),
    (
      Icons.airline_stops,
      'Beine ausschütteln',
      'Erst das eine, dann das andere.',
    ),
    (
      Icons.air,
      'Strecken und atmen',
      'Arme nach oben, tief ein und lange aus.',
    ),
  ];

  @override
  State<RestScreen> createState() => _RestScreenState();
}

class _RestScreenState extends State<RestScreen> {
  late final Timer _timer;
  int _elapsed = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _elapsed++);
      if (_elapsed < RestScreen.total) return;
      _timer.cancel();
      Navigator.of(context).pop(true);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final at = (_elapsed ~/ RestScreen.seconds).clamp(
      0,
      RestScreen.moves.length - 1,
    );
    final (icon, name, hint) = RestScreen.moves[at];
    final left = (at + 1) * RestScreen.seconds - _elapsed;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(icon, size: 110, color: ComicColors.green),
                const SizedBox(height: 16),
                Text(
                  name,
                  style: text.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                Text(hint, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                Text(
                  '$left',
                  style: const TextStyle(
                    fontSize: 96,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 16),
                ComicBar(value: _elapsed / RestScreen.total, label: 'Pause'),
                const SizedBox(height: 8),
                Text(
                  'Übung ${at + 1} von ${RestScreen.moves.length}. '
                  'Nur so weit, wie es angenehm ist.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Restweg eines laufenden Umwegs, sonst nichts.
class DetourLine extends StatelessWidget {
  const DetourLine(this.journey, {super.key});

  final Journey journey;

  @override
  Widget build(BuildContext context) {
    final detour = journey.detours.firstOrNull;
    if (detour == null) return const SizedBox.shrink();
    final names =
        (journey.content.texts['encounters'] as Json)[detour.encounter] as Json;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        'Umweg „${names[detour.option]}“: erst noch '
        '${formatSteps(journey.stepsToDetourEnd)} Schritte',
        style: const TextStyle(fontWeight: FontWeight.w900),
      ),
    );
  }
}
