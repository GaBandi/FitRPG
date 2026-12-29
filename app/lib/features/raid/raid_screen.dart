import 'dart:async';

import 'package:fitness_world/fitness_world.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/comic.dart';
import '../../core/providers.dart';
import '../../core/save_store.dart';
import '../home/home_screen.dart';
import '../training/exercise_picker.dart';
import '../training/fight/enemy_art.dart';
import '../training/fight/fight_screen.dart';
import '../training/training_settings.dart';
import '../world/adventure_fight.dart';
import '../world/world_controller.dart';
import 'practice_raid.dart';
import 'raid_boss.dart';
import 'raid_link.dart';
import 'raid_team.dart';

/// Hier landen Einladungen, auch wenn der Raid woanders geöffnet wurde.
const _invitePage = 'https://gabandi.github.io/FitRPG/spiel/';

const _mates = ['Bot Mia', 'Bot Ben', 'Bot Lea', 'Bot Tom'];

/// Ein Raid von der Einladung bis zum gemeinsamen Kampf.
class RaidScreen extends ConsumerStatefulWidget {
  const RaidScreen({super.key, this.invite, this.server = raidServer});

  /// Code aus einem Einladungslink.
  final String? invite;

  /// Leer, solange es keinen Server gibt.
  final String server;

  @override
  ConsumerState<RaidScreen> createState() => _RaidScreenState();
}

class _RaidScreenState extends ConsumerState<RaidScreen> {
  static const _area = 'raid';

  final _name = TextEditingController();
  late final _code = TextEditingController(text: widget.invite);

  /// Kennt nur der Server. Damit findet man nach einem Neuladen seinen Platz.
  String _id = newRaidId();
  bool _loaded = false, _practice = false;
  int _stars = 1;
  RaidLink? _link;

  bool get _online =>
      widget.server.isNotEmpty && ref.read(raidConnectProvider) != null;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final data = (await ref.read(saveStoreProvider).read(_area))?.data ?? {};
    if (!mounted) return;
    setState(() {
      _name.text = data['name'] as String? ?? '';
      _id = data['id'] as String? ?? _id;
      if (_code.text.isEmpty) _code.text = data['code'] as String? ?? '';
      _loaded = true;
    });
  }

  Future<void> _save(String code) => ref
      .read(saveStoreProvider)
      .write(
        _area,
        SaveDocument(
          version: 1,
          data: {'name': _name.text.trim(), 'id': _id, 'code': code},
        ),
      );

  @override
  void dispose() {
    _link?.dispose();
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  void _connect(String code, {int? create}) {
    final connect = ref.read(raidConnectProvider)!;
    final name = _name.text.trim();
    unawaited(_save(code));
    _enter(
      ({required first}) => connect(
        Uri.parse('${widget.server}/raid/$code').replace(
          queryParameters: {
            'id': _id,
            'name': name,
            if (first && create != null) 'neu': '$create',
          },
        ),
      ),
    );
  }

  void _enter(
    RaidSocket Function({required bool first}) open, {
    bool practice = false,
  }) {
    FocusScope.of(context).unfocus();
    setState(() {
      _practice = practice;
      _link = RaidLink(open);
    });
  }

  void _create() {
    if (_named()) _connect(newRaidCode(), create: _stars);
  }

  void _join() {
    final code = readRaidCode(_code.text);
    if (code == null) {
      return _say('Der Code hat fünf Zeichen, zum Beispiel K7RMA.');
    }
    if (_named()) _connect(code);
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  bool _named() {
    if (_name.text.trim().isNotEmpty) return true;
    _say('Gib dir oben erst einen Spitznamen.');
    return false;
  }

  void _train() {
    final name = _name.text.trim();
    _enter(
      ({required first}) => PracticeRaid(name.isEmpty ? 'Du' : name, _mates),
      practice: true,
    );
  }

  void _leave() {
    final link = _link;
    setState(() => _link = null);
    link?.dispose();
  }

  Future<void> _fight(RaidLink link) async {
    final journey = ref.read(worldProvider).value;
    final settings = ref.read(trainingSettingsProvider).value;
    if (journey == null || settings == null) return;
    if (journey.safetyHold && !await confirmSafety(context, ref, journey)) {
      return;
    }
    final state = link.state;
    if (!mounted || state == null) return;
    final exercise = settings.exercise;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FightScreen(
          rules: journey.rules,
          enemy: raidBoss(state.max),
          exercise: exercise,
          setup: FightSetup(
            share: journey.fitness.containsKey(exercise.id)
                ? journey.share(exercise.id)
                : settings.intensity.share,
            // Alle kämpfen gleich stark, es zählt nur die Bewegung.
            gear: const [],
            level: 1,
            raid: link,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final journey = ref.watch(worldProvider).value;
    final settings = ref.watch(trainingSettingsProvider).value;
    final link = _link;
    final Widget body;
    if (!_loaded || journey == null || settings == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (link == null) {
      body = _entrance();
    } else {
      body = ListenableBuilder(
        listenable: link,
        builder: (context, _) => _lobby(link, journey, settings),
      );
    }
    return PopScope(
      canPop: link == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Raid'),
          leading: link != null
              ? IconButton(
                  tooltip: 'Raid verlassen',
                  icon: const Icon(Icons.close),
                  onPressed: _leave,
                )
              : Navigator.of(context).canPop()
              ? null
              : IconButton(
                  tooltip: 'Zum Spiel',
                  icon: const Icon(Icons.home),
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
                  ),
                ),
        ),
        body: SafeArea(child: body),
      ),
    );
  }

  Widget _boss() => const SizedBox(height: 170, child: EnemyArt(raidBossId));

  Widget _entrance() {
    final text = Theme.of(context).textTheme;
    final invited = widget.invite != null;
    final join = [
      TextField(
        controller: _code,
        autocorrect: false,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(
          labelText: 'Code oder Einladungslink',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (_) => _join(),
      ),
      const SizedBox(height: 10),
      FilledButton.icon(
        icon: const Icon(Icons.login),
        label: const Text('Beitreten'),
        onPressed: _join,
      ),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _boss(),
        const SizedBox(height: 8),
        Text(
          raidBossName,
          style: text.headlineMedium,
          textAlign: TextAlign.center,
        ),
        const Text(
          'Zu groß für einen allein. Bis zu fünf Leute kämpfen gleichzeitig, '
          'jeder bei sich vor der Kamera, alle gegen denselben Lebensbalken.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        if (_online) ...[
          ComicPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _name,
                  maxLength: 16,
                  decoration: const InputDecoration(
                    labelText: 'Dein Spitzname',
                    helperText: 'Sehen alle in deinem Raid.',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (invited) ...[
            ComicPanel(
              color: ComicColors.lit,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Du bist eingeladen', style: text.titleLarge),
                  const SizedBox(height: 10),
                  ...join,
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          ComicPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Neuer Raid', style: text.titleLarge),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    for (final stars in raidStars.keys)
                      ButtonSegment(
                        value: stars,
                        label: FittedBox(child: _Stars(stars, size: 18)),
                      ),
                  ],
                  selected: {_stars},
                  onSelectionChanged: (s) => setState(() => _stars = s.single),
                ),
                const SizedBox(height: 6),
                Text('Gedacht für ${raidStars[_stars]!.people} Leute.'),
                const SizedBox(height: 10),
                FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Raid eröffnen'),
                  onPressed: _create,
                ),
              ],
            ),
          ),
          if (!invited) ...[
            const SizedBox(height: 12),
            ComicPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Raid beitreten', style: text.titleLarge),
                  const SizedBox(height: 10),
                  ...join,
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
        ] else ...[
          const ComicPanel(
            color: ComicColors.amber,
            child: Text(
              'Raids mit Freunden sind fertig gebaut, der Server dafür ist aber '
              'noch nicht eingerichtet. Bis dahin kannst du alles im Übungsraid '
              'ausprobieren.',
            ),
          ),
          const SizedBox(height: 12),
        ],
        ComicPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Übungsraid', style: text.titleLarge),
              const SizedBox(height: 4),
              const Text(
                'Allein ausprobieren. Vier simulierte Mitstreiter schlagen mit '
                'zu, echte Leute sind nicht dabei.',
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                icon: const Icon(Icons.smart_toy_outlined),
                label: const Text('Übungsraid starten'),
                onPressed: _train,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _lobby(RaidLink link, Journey journey, TrainingSettings settings) {
    final state = link.state;
    if (link.problem case final problem?) {
      return _Notice(problem.text, onBack: _leave);
    }
    if (state == null) {
      return const _Notice('Verbinde mit dem Raid …', busy: true);
    }
    final text = Theme.of(context).textTheme;
    final over = state.phase == RaidPhase.won || state.phase == RaidPhase.lost;
    final running = state.phase == RaidPhase.fight;
    final people = raidStars[state.stars]!.people;
    final here = state.players.where((p) => p.online).length;
    final exercise = settings.exercise;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (!link.connected)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Verbindung weg, ich versuche es weiter …',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: ComicColors.yellow),
                  ),
                ),
              if (over)
                RaidResult(state)
              else ...[
                _boss(),
                const SizedBox(height: 8),
                Text(
                  raidBossName,
                  style: text.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                Center(child: _Stars(state.stars)),
                const SizedBox(height: 8),
                ComicBar(
                  value: state.life / state.max,
                  label: 'Leben des Bosses',
                  color: ComicColors.red,
                ),
                const SizedBox(height: 16),
                if (_practice)
                  const ComicPanel(
                    color: ComicColors.amber,
                    child: Text(
                      'Übungsraid: Deine vier Mitstreiter sind simuliert.',
                    ),
                  )
                else
                  _Invite(state.code),
                const SizedBox(height: 12),
                ComicPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Dabei: $here von 5', style: text.titleLarge),
                      for (final p in state.players)
                        _PlayerRow(p, raidName(p, you: state.you)),
                      if (here < people)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            here < 2
                                ? 'Ihr müsst mindestens zu zweit sein.'
                                : 'Diese Stufe ist für $people Leute gedacht.',
                            style: const TextStyle(color: ComicColors.muted),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ExercisePicker(
                  selected: exercise,
                  onSelected: (e) => ref
                      .read(trainingSettingsProvider.notifier)
                      .save(exercise: e),
                ),
                if (!journey.fitness.containsKey(exercise.id)) ...[
                  const SizedBox(height: 12),
                  Text('Wie fordernd soll es sein?', style: text.titleMedium),
                  const SizedBox(height: 8),
                  SegmentedButton<Intensity>(
                    segments: [
                      for (final i in Intensity.values)
                        ButtonSegment(value: i, label: Text(i.label)),
                    ],
                    selected: {settings.intensity},
                    onSelectionChanged: (s) => ref
                        .read(trainingSettingsProvider.notifier)
                        .save(intensity: s.single),
                  ),
                ],
                const SizedBox(height: 12),
                IconLine(
                  Icons.sports_martial_arts,
                  '3 Runden mit je 45 Sekunden ${exercise.plural}, dazwischen '
                  'eine Minute Pause. ${exercise.advice}',
                ),
                IconLine(Icons.phone_iphone, exercise.placeHint),
                const IconLine(
                  Icons.timer_outlined,
                  'Sobald alle bereit sind, bleiben 20 Sekunden zum '
                  'Aufstellen. Die Uhr läuft für alle gleich.',
                ),
                const IconLine(
                  Icons.favorite_outline,
                  'Wärm dich kurz auf. Bei Schmerzen oder Schwindel hör '
                  'sofort auf, die anderen kämpfen weiter.',
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: Icon(over ? Icons.replay : Icons.play_arrow),
              label: Text(
                over
                    ? 'Noch einmal'
                    : running
                    ? 'Kampf läuft, einsteigen'
                    : 'Ich bin bereit',
              ),
              onPressed: !link.connected
                  ? null
                  : over
                  ? link.again
                  : () => unawaited(_fight(link)),
            ),
          ),
        ),
      ],
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars(this.count, {this.size = 24});

  final int count;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$count Sterne',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          Icon(Icons.star, size: size, color: ComicColors.yellow),
      ],
    ),
  );
}

class _Invite extends StatelessWidget {
  const _Invite(this.code);

  final String code;

  String get _link => '$_invitePage?raid=$code';

  @override
  Widget build(BuildContext context) => ComicPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Eyebrow('Raid-Code'),
        SelectableText(
          code,
          style: const TextStyle(
            fontFamily: displayFont,
            fontSize: 44,
            height: 1.1,
            letterSpacing: 6,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Builder(
              builder: (context) => OutlinedButton.icon(
                icon: const Icon(Icons.ios_share),
                label: const Text('Einladen'),
                onPressed: () => unawaited(_share(context)),
              ),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.copy),
              label: const Text('Link kopieren'),
              onPressed: () => unawaited(_copy(context)),
            ),
          ],
        ),
      ],
    ),
  );

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: _link));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Link kopiert.')));
  }

  Future<void> _share(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: 'Komm mit in den Raid gegen das $raidBossName: $_link',
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } on Object {
      // Manche Browser können nicht teilen.
      if (context.mounted) await _copy(context);
    }
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow(this.player, this.name);

  final RaidPlayer player;
  final String name;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        CircleAvatar(radius: 7, backgroundColor: raidColor(player.nr)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        ComicTag(
          !player.online
              ? 'weg'
              : player.ready
              ? 'bereit'
              : 'wartet',
          color: player.online && player.ready ? ComicColors.green : null,
        ),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, {this.busy = false, this.onBack});

  final String text;
  final bool busy;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 20,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (busy) const CircularProgressIndicator(),
          if (onBack != null)
            FilledButton(onPressed: onBack, child: const Text('Zurück')),
        ],
      ),
    ),
  );
}
