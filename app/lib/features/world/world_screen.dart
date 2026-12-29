import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/art.dart';
import '../../core/comic.dart';
import '../hero/shop_screen.dart';
import '../steps/steps_card.dart';
import '../story/story_view.dart';
import '../training/fight/enemy_art.dart';
import 'adventure_fight.dart';
import 'clues.dart';
import 'map_painter.dart';
import 'stops.dart';
import 'world_controller.dart';

/// Die Karte und alles, was unterwegs wartet.
class WorldScreen extends ConsumerWidget {
  const WorldScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final world = ref.watch(worldProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Karte')),
      body: switch (world) {
        AsyncValue(:final value?) => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            WorldMap(value),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StagePanel(value),
                  const SizedBox(height: 16),
                  _Here(value),
                  const SizedBox(height: 16),
                  CluePanel(value),
                  WaitingList(value),
                ],
              ),
            ),
          ],
        ),
        AsyncError() => const Center(
          child: Text('Der Spielstand lässt sich nicht lesen.'),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

Future<void> _confirmTravel(
  BuildContext context,
  WidgetRef ref,
  Journey journey,
  String place,
) async {
  final content = journey.content;
  final target = journey.destinations
      .where((d) => d.place == place)
      .firstOrNull;
  final visited = journey.visited.contains(place);
  final go = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: ComicColors.paper,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              content.name('places', place),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 4),
            Text(
              visited || target != null
                  ? content.text('places', place)
                  : 'Hier warst du noch nicht.',
            ),
            const SizedBox(height: 16),
            if (target == null)
              Text(
                place == journey.place && journey.trip == null
                    ? 'Hier bist du gerade.'
                    : journey.trip != null
                    ? 'Du bist gerade unterwegs.'
                    : 'Von hier aus führt kein direkter Weg dorthin.',
              )
            else if (target.locked)
              const Text('Der Wächter lässt dich noch nicht vorbei.')
            else
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text('Losgehen, ${formatSteps(target.steps)} Schritte'),
              ),
          ],
        ),
      ),
    ),
  );
  if (go == true) await ref.read(worldProvider.notifier).travelTo(place);
}

class WorldMap extends ConsumerWidget {
  const WorldMap(this.journey, {super.key});

  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = {for (final d in journey.destinations) d.place};
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxWidth * 1.25);
        final hero = heroPoint(journey, size);
        return SizedBox.fromSize(
          size: size,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              const Positioned.fill(
                child: Art('map_eschental', fit: BoxFit.cover),
              ),
              CustomPaint(size: size, painter: MapPainter(journey)),
              for (final place in journey.places)
                _node(
                  context,
                  ref,
                  place,
                  mapPoint(place, size),
                  size,
                  open.contains(place['id']),
                ),
              Positioned(
                left: hero.dx - (journey.trip == null ? -10 : 22),
                top: hero.dy - (journey.trip == null ? 26 : 38),
                child: const IgnorePointer(
                  child: Art('hero', size: 44, icon: Icons.location_on),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _node(
    BuildContext context,
    WidgetRef ref,
    Json place,
    Offset at,
    Size size,
    bool reachable,
  ) {
    const width = 116.0;
    final id = place['id'] as String;
    final visited = journey.visited.contains(id);
    final known =
        visited ||
        reachable ||
        journey.target == id ||
        journey.routes.any(
          (r) =>
              (r['from'] == id && journey.visited.contains(r['to'])) ||
              (r['to'] == id && journey.visited.contains(r['from'])),
        );
    final guarded =
        visited && place['gate'] != null && !journey.cleared.contains(id);
    final name = known ? journey.content.name('places', id) : '?';
    final art = Art(
      known ? 'place_${place['kind']}' : 'place_unknown',
      icon: Icons.place,
    );
    return Positioned(
      left: (at.dx - width / 2).clamp(2, size.width - width - 2),
      top: at.dy - 54,
      width: width,
      child: Semantics(
        button: known,
        label: known ? name : 'Unbekannter Ort',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: known
              ? () => unawaited(_confirmTravel(context, ref, journey, id))
              : null,
          child: Column(
            children: [
              SizedBox.square(
                dimension: 76,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(child: visited ? art : _dimmed(art)),
                    if (guarded)
                      const Positioned(
                        left: -8,
                        top: -2,
                        child: Art('guard', size: 32, icon: Icons.warning),
                      ),
                  ],
                ),
              ),
              if (known)
                Container(
                  margin: const EdgeInsets.only(top: 1),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: ComicColors.card,
                    // Das Ziel der Etappe leuchtet.
                    border: Border.all(
                      color: journey.stage?.places.contains(id) ?? false
                          ? ComicColors.ember
                          : ComicColors.line,
                      width: 1.5,
                    ),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    name,
                    maxLines: 1,
                    textScaler: MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.15),
                    style: const TextStyle(
                      color: ComicColors.text,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Noch nicht besuchte Orte liegen im Dunkeln.
  static Widget _dimmed(Widget art) => ColorFiltered(
    colorFilter: const ColorFilter.matrix([
      .38, .18, .06, 0, 6, //
      .1, .42, .08, 0, 6,
      .12, .2, .4, 0, 16,
      0, 0, 0, 1, 0,
    ]),
    child: art,
  );
}

/// Wo man ist, wie weit es noch ist und wohin es weitergehen kann.
class _Here extends ConsumerWidget {
  const _Here(this.journey);

  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = journey.content;
    final text = Theme.of(context).textTheme;
    final gate = journey.trip == null && journey.gateClosed
        ? journey.placeData(journey.place)['gate'] as String
        : null;
    return ComicPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TripStatus(journey),
          if (journey.trip != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () =>
                  unawaited(ref.read(worldProvider.notifier).turnBack()),
              child: const Text('Umkehren'),
            ),
          ] else ...[
            const SizedBox(height: 4),
            Text(content.text('places', journey.place)),
            if (gate != null) ...[
              const SizedBox(height: 8),
              Text(
                gate != journey.boss.enemy
                    ? '${content.name('enemies', gate)} versperrt den Weg zu '
                          'neuen Orten.'
                    : journey.cluesMissing > 0
                    ? '${content.name('enemies', gate)} hält sich hier '
                          'versteckt. Dir fehlen noch Hinweise.'
                    : '${content.name('enemies', gate)} erwartet dich!',
                style: const TextStyle(
                  color: ComicColors.red,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text('Wohin als Nächstes?', style: text.titleMedium),
            for (final d in journey.destinations)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton.icon(
                  icon: Icon(d.locked ? Icons.lock : Icons.directions_walk),
                  label: Text(
                    '${content.name('places', d.place)} · '
                    '${formatSteps(d.steps)} Schritte',
                  ),
                  onPressed: d.locked
                      ? null
                      : () => unawaited(
                          _confirmTravel(context, ref, journey, d.place),
                        ),
                ),
              ),
          ],
          for (final shop in journey.shops)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: FilledButton.icon(
                icon: const Icon(Icons.storefront),
                label: Text(content.label('shops', shop)),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => ShopScreen(shop)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Überschrift, Balken und Restweg. Auch auf der Startseite.
class TripStatus extends StatelessWidget {
  const TripStatus(this.journey, {super.key});

  final Journey journey;

  @override
  Widget build(BuildContext context) {
    final content = journey.content;
    final title = Theme.of(context).textTheme.titleLarge;
    final target = journey.target;
    if (target == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(content.name('places', journey.place), style: title),
          DetourLine(journey),
          if (journey.bank >= 1)
            Text(
              '${formatSteps(journey.bank.floor())} Schritte im Vorrat',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Unterwegs: ${content.name('places', target)}', style: title),
        const SizedBox(height: 8),
        ComicBar(value: journey.tripProgress, label: 'Weg geschafft'),
        const SizedBox(height: 4),
        Text('Noch ${formatSteps(journey.stepsToTarget)} Schritte'),
        DetourLine(journey),
      ],
    );
  }
}

/// Offene Kämpfe und Truhen. Man holt sie nach, wann es passt.
class WaitingList extends ConsumerWidget {
  const WaitingList(this.journey, {super.key});

  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = journey.content;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (journey.stops.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Unterwegs passiert', style: text.titleLarge),
          for (final stop in journey.stops)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: StopPanel(journey, stop),
            ),
        ],
        if (journey.chests.isNotEmpty || journey.offers.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Gefunden', style: text.titleLarge),
          for (final offer in journey.offers.keys)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OfferPanel(offer),
            ),
          for (final MapEntry(:key, value: chest) in journey.chests.entries)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ComicPanel(
                color: ComicColors.amber,
                onTap: () =>
                    unawaited(openFoundChest(context, ref, key, chest)),
                child: Row(
                  children: [
                    Art(
                      chest == 'geldbeutel' ? 'purse' : 'chest',
                      size: 52,
                      icon: Icons.inventory_2,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        content.label('chests', chest),
                        style: text.titleMedium,
                      ),
                    ),
                    const Text('Öffnen'),
                  ],
                ),
              ),
            ),
        ],
        if (journey.fights.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Offene Kämpfe', style: text.titleLarge),
          for (final fight in journey.fights)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ComicPanel(
                padding: const EdgeInsets.all(10),
                onTap: () =>
                    unawaited(openAdventureFight(context, ref, fight.key)),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: 84,
                      child: EnemyArt(fight.enemy),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Eyebrow(
                            'Kampf wartet',
                            color: ComicColors.ember,
                          ),
                          Text(
                            content.name('enemies', fight.enemy),
                            style: text.titleLarge,
                          ),
                          Text(
                            [
                              fight.isGate
                                  ? 'Wächter: ${content.name('places', fight.key.substring(5))}'
                                  : 'Gegner Level ${content.enemies[fight.enemy]!.level}',
                              if (fight.life != null) 'verwundet',
                            ].join(' · '),
                          ),
                        ],
                      ),
                    ),
                    const _FightBadge(),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// Glühender Knopf neben einem offenen Kampf.
class _FightBadge extends StatelessWidget {
  const _FightBadge();

  @override
  Widget build(BuildContext context) => Container(
    width: 50,
    height: 50,
    decoration: BoxDecoration(
      gradient: emberGradient,
      borderRadius: BorderRadius.circular(16),
    ),
    padding: const EdgeInsets.all(12),
    child: const CustomPaint(painter: _SwordPainter()),
  );
}

class _SwordPainter extends CustomPainter {
  const _SwordPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.drawPath(
      Path()
        ..moveTo(s * .96, s * .04)
        ..lineTo(s * .34, s * .66)
        ..moveTo(s * .12, s * .46)
        ..lineTo(s * .54, s * .88)
        ..moveTo(s * .28, s * .72)
        ..lineTo(s * .06, s * .94),
      Paint()
        ..color = ComicColors.ink
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * .13,
    );
  }

  @override
  bool shouldRepaint(_SwordPainter old) => false;
}
