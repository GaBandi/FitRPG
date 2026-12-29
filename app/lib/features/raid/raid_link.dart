import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Adresse des Raid-Servers aus `raid-server/`, zum Beispiel
/// `wss://fitrpg-raid.beispiel.workers.dev`. Leer heißt: noch keiner da, dann
/// gibt es nur den Übungsraid.
const raidServer = String.fromEnvironment('RAID_SERVER');

/// Eine Leitung zum Raid. Im Browser ein WebSocket, im Übungsraid eine
/// Nachbildung ohne Netz.
abstract interface class RaidSocket {
  Stream<String> get messages;

  /// Schließgrund, sobald die Leitung weg ist.
  Future<int> get closed;
  void send(String text);
  void close();
}

typedef RaidConnect = RaidSocket Function(Uri address);

/// `null`, wo es noch keine Raids gibt, zurzeit auf dem iPhone.
final raidConnectProvider = Provider<RaidConnect?>((ref) => null);

enum RaidPhase { lobby, fight, won, lost }

/// Warum die Leitung endgültig zu ist.
enum RaidProblem {
  unknown(
    'Diesen Raid gibt es nicht mehr. Prüf den Code oder eröffne selbst einen.',
  ),
  full('Dieser Raid ist schon voll.'),
  replaced('Du hast diesen Raid in einem anderen Fenster geöffnet.');

  const RaidProblem(this.text);
  final String text;

  static RaidProblem? of(int code) => switch (code) {
    4004 => unknown,
    4003 => full,
    4001 => replaced,
    _ => null,
  };
}

class RaidPlayer {
  RaidPlayer(Map<String, Object?> j)
    : nr = j['nr']! as int,
      name = j['name']! as String,
      online = j['online']! as bool,
      ready = j['ready']! as bool,
      damage = (j['damage']! as num).toDouble(),
      reps = j['reps']! as int,
      grade = j['grade']! as int;

  final int nr, reps, grade;
  final String name;
  final bool online, ready;
  final double damage;
}

/// Ein Stand vom Server.
class RaidState {
  RaidState(Map<String, Object?> j)
    : code = j['code']! as String,
      stars = j['stars']! as int,
      phase = RaidPhase.values.byName(j['phase']! as String),
      life = (j['life']! as num).toDouble(),
      max = (j['max']! as num).toDouble(),
      clock = (j['clock'] as num?)?.toDouble(),
      you = j['you'] as int?,
      ack = j['ack']! as int,
      players = [
        for (final p in j['players']! as List)
          RaidPlayer((p as Map).cast<String, Object?>()),
      ],
      hitBy = (j['hit'] as Map?)?['nr'] as int?;

  final String code;
  final int stars, ack;
  final RaidPhase phase;
  final double life, max;

  /// Millisekunden seit dem Start, vorher negativ.
  final double? clock;
  final int? you;
  final List<RaidPlayer> players;

  /// Wer gerade getroffen hat.
  final int? hitBy;

  RaidPlayer? get me => players.where((p) => p.nr == you).firstOrNull;
}

/// Hält die Verbindung zu einem Raid, auch über Funklöcher hinweg.
class RaidLink extends ChangeNotifier {
  RaidLink(this._open, {double Function()? now}) : _now = now ?? _stopwatch() {
    _connect();
    _pulse = Timer.periodic(const Duration(seconds: 5), (_) => _beat());
  }

  /// Öffnet eine Leitung. [first], solange noch nie ein Stand ankam.
  final RaidSocket Function({required bool first}) _open;
  final double Function() _now;
  static double Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsedMicroseconds / 1e6;
  }

  RaidSocket? _socket;
  StreamSubscription<String>? _messages;
  Timer? _pulse, _retry;
  int _tries = 0, _count = 0;
  double _heard = 0;
  bool _wantsReady = false, _disposed = false;
  double? _startedAt;

  /// Treffer, die der Server noch nicht bestätigt hat.
  final _pending = <({int n, double damage, int grade})>[];

  RaidState? state;
  RaidProblem? problem;
  bool connected = false;

  /// Sekunden seit dem Start der ersten Runde, `null` vor dem Vorlauf.
  double? get clock => _startedAt == null ? null : _now() - _startedAt!;

  /// Leben des Bosses, eigene unbestätigte Treffer schon abgezogen.
  double get life =>
      max(0, _pending.fold(state?.life ?? 0, (left, hit) => left - hit.damage));

  void _connect() {
    if (_disposed) return;
    final socket = _socket = _open(first: state == null);
    _heard = _now();
    _messages = socket.messages.listen((text) => _onMessage(socket, text));
    unawaited(socket.closed.then((code) => _onClosed(socket, code)));
  }

  void _onMessage(RaidSocket socket, String text) {
    if (_disposed || socket != _socket) return;
    _heard = _now();
    if (text == 'pong') return;
    final next = RaidState((jsonDecode(text) as Map).cast<String, Object?>());
    final fresh = !connected;
    connected = true;
    _tries = 0;
    state = next;
    if (next.phase == RaidPhase.won || next.phase == RaidPhase.lost) {
      _wantsReady = false;
    }
    if (next.phase == RaidPhase.lobby) {
      _startedAt = null;
      _count = 0;
      _pending.clear();
      if (fresh && _wantsReady) _sendReady();
    } else {
      if (next.clock case final clock?) {
        final startedAt = _now() - clock / 1000;
        // Kleine Schwankungen im Netz sollen die Uhr nicht zappeln lassen.
        if (_startedAt == null || (startedAt - _startedAt!).abs() > .3) {
          _startedAt = startedAt;
        }
      }
      _count = max(_count, next.ack);
      _pending.removeWhere((hit) => hit.n <= next.ack);
      if (fresh) _pending.forEach(_sendHit);
    }
    notifyListeners();
  }

  void _onClosed(RaidSocket socket, int code) {
    if (_disposed || socket != _socket) return;
    unawaited(_messages?.cancel());
    _socket = null;
    connected = false;
    problem = RaidProblem.of(code);
    if (problem == null) {
      final wait = Duration(milliseconds: 500 * (1 << min(_tries++, 4)));
      _retry = Timer(wait, _connect);
    }
    notifyListeners();
  }

  /// Merkt auch, wenn eine Leitung tot ist, ohne sich abzumelden.
  void _beat() {
    final socket = _socket;
    if (socket == null) return;
    if (_now() - _heard > 12) {
      socket.close();
      _onClosed(socket, 1006);
    } else {
      socket.send('ping');
    }
  }

  void _send(Map<String, Object?> message) {
    if (connected) _socket?.send(jsonEncode(message));
  }

  void _sendReady() => _send({'t': 'ready', 'on': _wantsReady});
  void _sendHit(({int n, double damage, int grade}) hit) =>
      _send({'t': 'hit', 'n': hit.n, 'damage': hit.damage, 'grade': hit.grade});

  void ready({required bool on}) {
    _wantsReady = on;
    _sendReady();
  }

  void hit(double damage, int grade) {
    if (state?.phase != RaidPhase.fight) return;
    final hit = (n: ++_count, damage: damage, grade: grade);
    _pending.add(hit);
    _sendHit(hit);
    notifyListeners();
  }

  void again() => _send({'t': 'again'});

  @override
  void dispose() {
    _disposed = true;
    _pulse?.cancel();
    _retry?.cancel();
    unawaited(_messages?.cancel());
    _socket?.close();
    super.dispose();
  }
}

/// Buchstaben und Ziffern ohne Verwechslungsgefahr.
const _codeLetters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

String newRaidCode([Random? random]) {
  final r = random ?? Random.secure();
  return [
    for (var i = 0; i < 5; i++) _codeLetters[r.nextInt(_codeLetters.length)],
  ].join();
}

/// Macht aus einer Eingabe oder einem ganzen Einladungslink einen Code.
String? readRaidCode(String text) {
  final link = RegExp('[?&]raid=([^&#]+)').firstMatch(text)?.group(1);
  final code = (link ?? text).trim().toUpperCase();
  return RegExp('^[$_codeLetters]{5}\$').hasMatch(code) ? code : null;
}

String newRaidId([Random? random]) {
  final r = random ?? Random.secure();
  return [for (var i = 0; i < 24; i++) r.nextInt(36).toRadixString(36)].join();
}
