import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/comic.dart';
import '../fire/fire_view.dart';
import '../fitness_test/fitness_test_screen.dart';
import '../gym/partner_view.dart';
import '../hero/gear_view.dart';
import '../hero/item_view.dart';
import '../story/story_view.dart';
import '../training/exercise_picker.dart';
import '../training/fight/enemy_art.dart';
import '../training/fight/fight_screen.dart';
import '../training/motion/exercise.dart';
import '../training/training_settings.dart';
import 'boss_view.dart';
import 'world_controller.dart';

/// Öffnet einen Kampf. Ohne Einstufung kommt zuerst der Einstiegstest.
Future<void> openAdventureFight(
  BuildContext context,
  WidgetRef ref,
  String key,
) async {
  final navigator = Navigator.of(context);
  if (ref.read(worldProvider).value!.untested.isNotEmpty) {
    final done = await navigator.push(
      MaterialPageRoute<bool>(builder: (_) => const FitnessTestScreen()),
    );
    if (done != true || !navigator.mounted) return;
  }
  await navigator.push(
    MaterialPageRoute<void>(builder: (_) => AdventureFightScreen(key)),
  );
}

/// Vorbereitung auf einen Kampf der Reise.
class AdventureFightScreen extends ConsumerStatefulWidget {
  const AdventureFightScreen(this.fightKey, {super.key});

  final String fightKey;

  @override
  ConsumerState<AdventureFightScreen> createState() => _AdventureFightState();
}

class _AdventureFightState extends ConsumerState<AdventureFightScreen> {
  Exercise _exercise = gameExercises.first;
  bool _hero = false, _eased = false;
  BossPlan _plan = BossPlan.both;

  @override
  Widget build(BuildContext context) {
    // Hält die gewählte Kamera für den Kampf bereit.
    ref.watch(trainingSettingsProvider);
    final journey = ref.watch(worldProvider).value;
    final open = journey?.fights
        .where((f) => f.key == widget.fightKey)
        .firstOrNull;
    // Nach dem Sieg gibt es den Kampf nicht mehr, der Bildschirm schließt sich.
    if (journey == null || open == null) return const Scaffold();

    final content = journey.content;
    final enemy = content.enemies[open.enemy]!;
    final text = Theme.of(context).textTheme;
    final left = journey.fightsLeft(ref.read(worldProvider.notifier).today);
    final hero = open.life == null ? _hero : open.hero;
    final preview = Fight(
      journey.rules,
      enemy,
      shares: const {},
      heroMode: hero,
    );
    // Beim Boss und bei der Wachablösung gehören zwei Übungen zum Kampf.
    final planned = _planned(enemy);
    final canEase = journey.canEase(open);
    final eased = canEase && _eased;
    final variant = journey.fitness[_exercise.id]?.variant;
    final weakRounds = enemy.rounds
        .where((r) => r.weakTo == _exercise.id)
        .length;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          enemy.boss
              ? 'Boss'
              : open.isGate
              ? 'Wächter'
              : 'Kampf',
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SizedBox(height: 200, child: EnemyArt(enemy.id)),
                  const SizedBox(height: 12),
                  Text(
                    content.name('enemies', enemy.id),
                    style: text.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    content.text('enemies', enemy.id),
                    textAlign: TextAlign.center,
                  ),
                  if (open.life case final life?) ...[
                    const SizedBox(height: 12),
                    ComicBar(
                      value: life / preview.enemyMaxLife,
                      label: 'Leben des Gegners',
                      color: ComicColors.red,
                    ),
                    const Text('Noch verwundet vom letzten Mal'),
                  ],
                  const SizedBox(height: 16),
                  if (enemy.quirk != null) ...[
                    QuirkPanel(
                      content: content,
                      enemy: enemy,
                      eased: eased,
                      onEased: canEase
                          ? (on) => setState(() => _eased = on)
                          : null,
                    ),
                    const SizedBox(height: 16),
                  ],
                  WornGearPanel(journey),
                  const SizedBox(height: 16),
                  if (enemy.canBefriend && !journey.isFriend(enemy.id)) ...[
                    FriendshipBar(journey, enemy.id),
                    const SizedBox(height: 16),
                  ],
                  if (journey.friends.isNotEmpty) ...[
                    PartnerPanel(journey),
                    const SizedBox(height: 16),
                  ],
                  if (enemy.boss) ...[
                    BossBriefing(
                      content: content,
                      enemy: enemy,
                      weakened: journey.weakenedPhases,
                      plan: _plan,
                      onPlan: (plan) => setState(() => _plan = plan),
                    ),
                    const SizedBox(height: 8),
                  ] else if (planned) ...[
                    PlanPicker(
                      plan: _plan,
                      onPlan: (plan) => setState(() => _plan = plan),
                    ),
                    const SizedBox(height: 8),
                  ] else if (gameExercises.length > 1) ...[
                    ExercisePicker(
                      selected: _exercise,
                      onSelected: (e) => setState(() => _exercise = e),
                    ),
                    const SizedBox(height: 8),
                  ],
                  IconLine(
                    Icons.sports_martial_arts,
                    '${enemy.rounds.length} Runden mit je '
                    '${preview.roundLength.round()} Sekunden '
                    '${planned ? _plan.label : _exercise.plural}'
                    '${planned || variant == null ? '' : ' (${content.label('variants', '${_exercise.id}.$variant')})'}. '
                    '${planned ? _plan.first(enemy).advice : _exercise.advice}',
                  ),
                  if (weakRounds > 0 && !planned)
                    IconLine(
                      Icons.bolt,
                      'In $weakRounds von ${enemy.rounds.length} Runden ist er '
                      'gegen ${_exercise.plural} besonders schwach.',
                    ),
                  IconLine(
                    Icons.phone_iphone,
                    planned
                        ? _plan.first(enemy).placeHint
                        : _exercise.placeHint,
                  ),
                  const IconLine(
                    Icons.favorite_outline,
                    'Wärm dich kurz auf. Bei Schmerzen oder Schwindel hör '
                    'sofort auf.',
                  ),
                  if (journey.heroModeUnlocked(
                    planned ? _plan.first(enemy).id : _exercise.id,
                  ))
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Heldenmodus'),
                      subtitle: const Text(
                        'Längere Runden, zäherer Gegner, mehr Gold',
                      ),
                      value: hero,
                      onChanged: open.life == null
                          ? (on) => setState(() => _hero = on)
                          : null,
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    left > 0
                        ? left == 1
                              ? 'Heute noch 1 Kampf'
                              : 'Heute noch $left Kämpfe'
                        : content.label('messages', 'dailyLimit'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Kampf starten'),
                    onPressed: left > 0
                        ? () => _start(journey, open, enemy, hero, eased)
                        : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static bool _planned(Enemy enemy) =>
      enemy.boss || enemy.quirk?.type == 'guard';

  Future<void> _start(
    Journey journey,
    OpenFight open,
    Enemy enemy,
    bool hero,
    bool eased,
  ) async {
    if (journey.safetyHold && !await confirmSafety(context, ref, journey)) {
      return;
    }
    if (!mounted) return;
    final controller = ref.read(worldProvider.notifier);
    final navigator = Navigator.of(context);
    final exercise = _planned(enemy) ? _plan.first(enemy) : _exercise;
    var won = false;
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => FightScreen(
          rules: journey.rules,
          enemy: enemy,
          exercise: exercise,
          setup: FightSetup(
            share: journey.share(exercise.id),
            switchTo: _planned(enemy) ? _plan.switchTo(enemy, journey) : null,
            weakened: enemy.boss ? journey.weakenedPhases : 0,
            gear: journey.boosts,
            level: journey.level,
            enemyLife: open.life,
            heroMode: hero,
            eased: eased,
            cheer: journey.partner == null
                ? null
                : PartnerCheer(
                    content: journey.content,
                    enemy: journey.partner!,
                  ),
            onEnded: (session) async {
              won = session.won;
              final reward = await controller.finishFight(
                open.key,
                session.fight,
                exercise.id,
              );
              final after = ref.read(worldProvider).value ?? journey;
              return RewardPanel(
                content: journey.content,
                reward: reward,
                friendNews: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StageNews(journey, after),
                    FriendNews(after, reward),
                    WeekNews(journey, after, controller.today),
                  ],
                ),
                note: won && enemy.boss ? bossVictory : null,
              );
            },
          ),
        ),
      ),
    );
    if (won && mounted) navigator.pop();
  }
}

/// Nach einem Ja bei den Sicherheitsfragen einmal nachfragen.
Future<bool> confirmSafety(
  BuildContext context,
  WidgetRef ref,
  Journey journey,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Erst abklären'),
      content: Text(journey.content.label('fitnessTest', 'safety_advice')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Später'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Ist abgeklärt'),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  await ref.read(worldProvider.notifier).clearSafetyHold();
  return true;
}
