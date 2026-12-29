import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'raid_boss.dart';
import 'raid_link.dart';

/// Ein Raid ohne Netz mit vier simulierten Mitstreitern. Spricht dieselben
/// Nachrichten wie der Server, dadurch läuft der ganze Rest unverändert.
class PracticeRaid implements RaidSocket {
  PracticeRaid(
    String name,
    this._mates, {
    double Function()? now,
    Random? random,
  }) : _random = random ?? Random() {
    final watch = Stopwatch()..start();
    _now = now ?? () => watch.elapsedMicroseconds / 1e6;
    _players = [
      for (final (i, n) in [name, ..._mates].indexed)
        _Fighter(i + 1, n, ready: i > 0),
    ];
    scheduleMicrotask(_tell);
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
  }

  final List<String> _mates;
  final Random _random;
  late final double Function() _now;
  late final List<_Fighter> _players;
  late final Timer _timer;
  final _out = StreamController<String>();
  final _closed = Completer<int>();

  final double _max = raidStars[5]!.life;
  late double _life = _max;
  RaidPhase _phase = RaidPhase.lobby;
  double? _startAt;

  @override
  Stream<String> get messages => _out.stream;
  @override
  Future<int> get closed => _closed.future;

  @override
  void send(String text) {
    if (text == 'ping') return _out.add('pong');
    final m = (jsonDecode(text) as Map).cast<String, Object?>();
    final me = _players.first;
    switch (m['t']) {
      case 'ready' when _phase == RaidPhase.lobby:
        me.ready = m['on']! as bool;
        if (me.ready) {
          _phase = RaidPhase.fight;
          _startAt = _now() + raidLeadSec;
          for (final p in _players.skip(1)) {
            p.next = 2 + _random.nextDouble() * 4;
          }
        }
      case 'again' when _phase == RaidPhase.won || _phase == RaidPhase.lost:
        _phase = RaidPhase.lobby;
        _life = _max;
        me.ready = false;
        for (final p in _players) {
          p.reset();
        }
      case 'hit' when _phase == RaidPhase.fight:
        me.last = m['n']! as int;
        return _hit(me, (m['damage']! as num).toDouble(), m['grade']! as int);
      default:
        return;
    }
    _tell();
  }

  void _tick() {
    if (_phase != RaidPhase.fight) return;
    final t = _now() - _startAt!;
    if (t >= raidFightSec + raidGraceSec) {
      _phase = RaidPhase.lost;
      return _tell();
    }
    // Runde von 45 Sekunden, dann eine Minute Pause.
    if (t < 0 || t >= raidFightSec || t % 105 >= 45) return;
    for (final p in _players.skip(1)) {
      if (t < p.next || _phase != RaidPhase.fight) continue;
      p.next = max(p.next, t - 5) + 4.2 + _random.nextDouble() * 1.6;
      _hit(p, 11 + _random.nextDouble() * 6, 72 + _random.nextInt(24));
    }
  }

  void _hit(_Fighter p, double damage, int grade) {
    final dealt = min(damage, _life);
    _life -= dealt;
    p
      ..damage += dealt
      ..reps += 1
      ..grades += grade;
    if (_life < .5) {
      _life = 0;
      _phase = RaidPhase.won;
    }
    _tell(p.nr);
  }

  void _tell([int? hitBy]) {
    if (_out.isClosed) return;
    _out.add(
      jsonEncode({
        't': 'state',
        'code': '',
        'stars': 5,
        'phase': _phase.name,
        'life': _life,
        'max': _max,
        'clock': _phase == RaidPhase.fight ? (_now() - _startAt!) * 1000 : null,
        'you': 1,
        'ack': _players.first.last,
        'players': [for (final p in _players) p.toJson()],
        if (hitBy != null) 'hit': {'nr': hitBy},
      }),
    );
  }

  @override
  void close() {
    _timer.cancel();
    if (!_closed.isCompleted) _closed.complete(1000);
    unawaited(_out.close());
  }
}

class _Fighter {
  _Fighter(this.nr, this.name, {required this.ready});

  final int nr;
  final String name;
  bool ready;
  double damage = 0, next = 0;
  int reps = 0, grades = 0, last = 0;

  void reset() {
    damage = next = 0;
    reps = grades = last = 0;
  }

  Map<String, Object?> toJson() => {
    'nr': nr,
    'name': name,
    'online': true,
    'ready': ready,
    'damage': damage,
    'reps': reps,
    'grade': reps == 0 ? 0 : (grades / reps).round(),
  };
}
