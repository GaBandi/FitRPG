import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/art.dart';
import '../../core/comic.dart';
import '../hero/forge_screen.dart';
import '../hero/gear_view.dart';
import '../hero/item_view.dart';
import '../training/fight/enemy_art.dart';
import '../world/world_controller.dart';

String _stageText(Journey journey, String id, String key) =>
    ((journey.content.texts['stages'] as Json)[id] as Json)[key] as String;

String _placeNames(Journey journey, Stage stage) =>
    stage.places.map((p) => journey.content.name('places', p)).join(' oder ');

/// Die Etappe, die gerade ansteht. Antippen öffnet das ganze Kapitel.
class StagePanel extends StatelessWidget {
  const StagePanel(this.journey, {super.key});

  final Journey journey;

  @override
  Widget build(BuildContext context) {
    final content = journey.content;
    final text = Theme.of(context).textTheme;
    final stage = journey.stage;
    final done = journey.stagesDone.length, all = content.stages.length;
    return ComicPanel(
      color: ComicColors.violet,
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const StoryScreen())),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Eyebrow(
            stage == null
                ? content.label('story', 'chapter')
                : 'Etappe ${stage.id}',
            color: ComicColors.ember,
          ),
          Text(
            stage == null
                ? 'Kapitel geschafft!'
                : _stageText(journey, stage.id, 'name'),
            style: text.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            stage == null
                ? 'Das erste Glutstück gehört dir. Die Schmiede ist offen.'
                : 'Ziel: ${_placeNames(journey, stage)}',
          ),
          const SizedBox(height: 10),
          ComicBar(
            value: done / all,
            label: 'Kapitel geschafft',
            color: ComicColors.ember,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(child: Text('$done von $all Etappen')),
              const Icon(Icons.chevron_right),
            ],
          ),
        ],
      ),
    );
  }
}

/// Das Kapitel mit allen Etappen. Was noch kommt, verrät nur seinen Namen.
class StoryScreen extends ConsumerStatefulWidget {
  const StoryScreen({super.key});

  @override
  ConsumerState<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends ConsumerState<StoryScreen> {
  final _current = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Wer schon weiter ist, landet gleich bei seiner Etappe.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final journey = ref.read(worldProvider).value;
      final target = _current.currentContext;
      if (target == null || (journey?.stagesDone.isEmpty ?? true)) return;
      unawaited(Scrollable.ensureVisible(target, alignment: .3));
    });
  }

  @override
  Widget build(BuildContext context) {
    final journey = ref.watch(worldProvider).value;
    if (journey == null) return const Scaffold();
    final content = journey.content;
    return Scaffold(
      appBar: AppBar(title: const Text('Geschichte')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              content.label('story', 'chapter'),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(content.label('story', 'intro')),
            const SizedBox(height: 16),
            for (final stage in content.stages) ...[
              _StageTile(
                journey,
                stage,
                key: journey.stage?.id == stage.id ? _current : null,
              ),
              const SizedBox(height: 10),
            ],
            if (journey.embers > 0)
              ComicPanel(
                color: ComicColors.lit,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    IconLine(
                      Icons.local_fire_department,
                      '${content.label('story', 'ember')} gefunden. Die Schmiede '
                      'brennt wieder.',
                    ),
                    FilledButton.icon(
                      icon: const Icon(Icons.hardware),
                      label: const Text('Zur Schmiede'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ForgeScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StageTile extends StatelessWidget {
  const _StageTile(this.journey, this.stage, {super.key});

  final Journey journey;
  final Stage stage;

  @override
  Widget build(BuildContext context) {
    final content = journey.content;
    final done = journey.stagesDone.contains(stage.id);
    final now = journey.stage?.id == stage.id;
    return ComicPanel(
      color: now ? ComicColors.lit : ComicColors.card,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                done
                    ? Icons.check_circle
                    : now
                    ? Icons.flag
                    : Icons.lock,
                color: done
                    ? ComicColors.green
                    : now
                    ? ComicColors.ember
                    : ComicColors.muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${stage.id} ${_stageText(journey, stage.id, 'name')}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (stage.elite || stage.boss)
                Text(
                  stage.boss ? 'Boss' : 'Elite',
                  style: const TextStyle(
                    color: ComicColors.yellow,
                    fontWeight: FontWeight.w900,
                  ),
                ),
            ],
          ),
          if (done || now) ...[
            const SizedBox(height: 6),
            Text(_stageText(journey, stage.id, done ? 'done' : 'text')),
          ],
          if (now) ...[
            IconLine(Icons.place, 'Ziel: ${_placeNames(journey, stage)}'),
            for (final id in stage.enemies)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox.square(dimension: 52, child: EnemyArt(id)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            content.name('enemies', id),
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          if (content.enemies[id]! case final e
                              when e.quirk != null)
                            Text(
                              '${content.quirkText(e, 'name')}: '
                              '${content.quirkText(e, 'text')}',
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Macke des Gegners vor dem Kampf, mit dem Tipp dagegen.
class QuirkPanel extends StatelessWidget {
  const QuirkPanel({
    super.key,
    required this.content,
    required this.enemy,
    required this.eased,
    this.onEased,
  });

  final WorldContent content;
  final Enemy enemy;
  final bool eased;

  /// Nur gesetzt, wenn man die Macke abschwächen darf.
  final ValueChanged<bool>? onEased;

  @override
  Widget build(BuildContext context) => ComicPanel(
    color: ComicColors.amber,
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Macke: ${content.quirkText(enemy, 'name')}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(content.quirkText(enemy, 'text', eased: eased)),
        IconLine(Icons.lightbulb, content.quirkText(enemy, 'tip')),
        if (onEased case final onEased?)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Macke abschwächen'),
            subtitle: const Text('Die Beute bleibt gleich.'),
            value: eased,
            onChanged: onEased,
          ),
      ],
    ),
  );
}

/// Öffnet eine gefundene Truhe. Bei einer Etappe geht die Geschichte weiter.
Future<void> openFoundChest(
  BuildContext context,
  WidgetRef ref,
  String key,
  String chest,
) async {
  final reward = await ref.read(worldProvider.notifier).openChest(key);
  final journey = ref.read(worldProvider).value;
  if (!context.mounted || journey == null) return;
  final stage = switch (key.split(':')) {
    ['stage', final id, _] =>
      journey.content.stages.where((s) => s.id == id).firstOrNull,
    _ => null,
  };
  await showReward(
    context,
    journey.content,
    journey.content.label('chests', chest),
    reward,
    // Bei zwei Truhen erzählt nur die erste.
    story: stage != null && stage.chests.first == chest
        ? _stageText(journey, stage.id, 'done')
        : null,
  );
  if (reward.offer case final offer? when context.mounted) {
    await showOffer(context, offer);
  }
}

/// Eins von drei Teilen aussuchen. Wer später will, findet die Wahl auf der
/// Karte wieder.
Future<void> showOffer(BuildContext context, String key) =>
    showDialog<void>(context: context, builder: (_) => _OfferDialog(key));

class _OfferDialog extends ConsumerStatefulWidget {
  const _OfferDialog(this.offer);

  final String offer;

  @override
  ConsumerState<_OfferDialog> createState() => _OfferDialogState();
}

class _OfferDialogState extends ConsumerState<_OfferDialog> {
  bool _taking = false;

  Future<void> _take(String id) async {
    setState(() => _taking = true);
    await ref.read(worldProvider.notifier).takeOffer(widget.offer, id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final journey = ref.watch(worldProvider).value;
    final picks = journey?.offers[widget.offer] ?? const <String>[];
    return AlertDialog(
      insetPadding: const EdgeInsets.all(16),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      title: const Text('Such dir eins aus'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Eins gehört dir, der Rest bleibt hier.'),
              const SizedBox(height: 12),
              for (final id in picks)
                ItemPanel(
                  content: journey!.content,
                  item: journey.content.items[id]!,
                  action: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ItemSetBonuses(journey, journey.content.items[id]!),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: _taking ? null : () => unawaited(_take(id)),
                        child: const Text('Nehmen'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Später entscheiden'),
        ),
      ],
    );
  }
}

/// Eine aufgeschobene Beutewahl in der Liste der Fundstücke.
class OfferPanel extends StatelessWidget {
  const OfferPanel(this.offer, {super.key});

  final String offer;

  @override
  Widget build(BuildContext context) => ComicPanel(
    color: ComicColors.amber,
    onTap: () => unawaited(showOffer(context, offer)),
    child: Row(
      children: [
        const Art('chest', size: 52, icon: Icons.inventory_2),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'Beute zum Aussuchen',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(width: 8),
        const Text('Wählen'),
      ],
    ),
  );
}

/// Nach einem Sieg: Die Etappe ist geschafft, ihre Truhe wartet.
class StageNews extends StatelessWidget {
  const StageNews(this.before, this.after, {super.key});

  final Journey before, after;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final id in after.stagesDone.difference(before.stagesDone))
        IconLine(
          Icons.flag,
          'Etappe $id „${_stageText(after, id, 'name')}“ geschafft! '
          'Deine Truhe wartet auf der Karte.',
        ),
    ],
  );
}
