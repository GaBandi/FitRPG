import 'dart:math';

import 'world_content.dart';

/// Eine Stufe des Feuers. [index] 0 ist die kleinste.
typedef FireStage = ({int index, String id, int from, int goldPct});

/// Was am Ende einer verpassten Woche passiert ist.
enum FireNews { saved, fell, out }

/// Wochenziel und Streak: das Feuer im Gym.
///
/// Eine Woche geht von Montag bis Sonntag und heißt wie ihr Montag. Aktive Tage
/// stehen mit Datum im Spielstand, deshalb zählen nachgereichte Schritte noch
/// für die richtige Woche. Erst [settle] schließt vergangene Wochen ab.
class WeekFire {
  WeekFire(this._rules) : logs = _rules['startLogs'] as int;

  WeekFire.fromJson(this._rules, Json j)
      : goal = j['goal'] as int?,
        nextGoal = j['nextGoal'] as int?,
        streak = j['streak'] as int,
        best = j['best'] as int,
        total = j['total'] as int,
        logs = j['logs'] as int,
        paused = j['paused'] as bool,
        news = [
          for (final n in j['news'] as List)
            FireNews.values.byName(n as String),
        ],
        _open = j['open'] as String?,
        _done = j['done'] as String?,
        _safe = j['safe'] as String?,
        _easyUntil = j['easyUntil'] as String?,
        _days = {...(j['days'] as List).cast<String>()},
        _stretchDays = {...(j['stretchDays'] as List).cast<String>()};

  Json toJson() => {
        'goal': goal,
        'nextGoal': nextGoal,
        'streak': streak,
        'best': best,
        'total': total,
        'logs': logs,
        'paused': paused,
        'news': [for (final n in news) n.name],
        'open': _open,
        'done': _done,
        'safe': _safe,
        'easyUntil': _easyUntil,
        'days': [..._days],
        'stretchDays': [..._stretchDays],
      };

  final Json _rules;

  /// Aktive Tage pro Woche, `null` solange noch nichts gewählt ist.
  int? goal;

  /// Höheres Ziel, das erst am nächsten Montag gilt.
  int? nextGoal;

  /// Geschaffte Wochen, die das Feuer gerade zählt, und der Bestwert davon.
  int streak = 0;
  int best = 0;

  /// Alle je geschafften Wochen.
  int total = 0;

  /// Holzscheite. Jeder rettet eine verpasste Woche.
  int logs;
  bool paused = false;

  /// Verpasste Wochen, die der Spieler noch nicht gesehen hat.
  List<FireNews> news = [];

  /// Älteste noch nicht abgeschlossene Woche.
  String? _open;

  /// Letzte geschaffte Woche.
  String? _done;

  /// Woche, die zählen, aber nicht schaden kann: der Start oder die Rückkehr
  /// aus einer Pause.
  String? _safe;

  /// Bis zu dieser Woche genügt nach einer Pause das kleine Ziel.
  String? _easyUntil;

  Set<String> _days = {};
  Set<String> _stretchDays = {};

  // --- Kalender -----------------------------------------------------------

  static DateTime _date(String day) => DateTime.parse('${day}T00Z');

  static String _key(DateTime date) => date.toIso8601String().substring(0, 10);

  static String _plus(String day, int days) =>
      _key(_date(day).add(Duration(days: days)));

  /// Montag der Woche, in der [day] liegt.
  static String weekOf(String day) => _plus(day, 1 - _date(day).weekday);

  // --- Nachschlagen -------------------------------------------------------

  List<int> get goals => (_rules['goals'] as List).cast<int>();
  int get stepsPerDay => _rules['stepsPerDay'] as int;
  int get maxLogs => _rules['maxLogs'] as int;
  int get logEveryWeeks => _rules['logEveryWeeks'] as int;

  /// Geschaffte Wochen bis zum nächsten Holzscheit.
  int get weeksToNextLog => logEveryWeeks - total % logEveryWeeks;

  List<FireStage> get stages => [
        for (final (i, s) in (_rules['stages'] as List).cast<Json>().indexed)
          (
            index: i,
            id: s['id'] as String,
            from: s['fromWeek'] as int,
            goldPct: s['goldPct'] as int,
          ),
      ];

  /// Aktuelle Stufe, `null` wenn das Feuer aus ist.
  FireStage? get stage => stages.where((s) => s.from <= streak).lastOrNull;

  FireStage? get nextStage => stages.where((s) => s.from > streak).firstOrNull;

  int get goldPct => stage?.goldPct ?? 0;

  /// Stufen mit Trophäe. Ein Funke allein gibt noch keine.
  List<FireStage> get trophies => stages.sublist(1);

  bool hasTrophy(FireStage stage) => best >= stage.from;

  int _easy(int goal, String week) =>
      week.compareTo(_easyUntil ?? '') <= 0 ? min(goal, goals.first) : goal;

  /// Nötige aktive Tage in der Woche von [today].
  int target(String today) => _easy(goal ?? goals.first, weekOf(today));

  /// Die Woche von [today] ist geschafft.
  bool isDone(String today) => _done == weekOf(today);

  /// Diese Woche kann das Feuer nicht kleiner machen.
  bool isSafe(String today) => paused || _safe == weekOf(today);

  Set<String> _activeIn(String week) {
    final end = _plus(week, 7);
    bool within(String day) =>
        day.compareTo(week) >= 0 && day.compareTo(end) < 0;
    final days = _days.where(within).toSet();
    // Dehnen zählt einmal pro Woche, an einem sonst freien Tag.
    final stretched = _stretchDays.where((d) => within(d) && !days.contains(d));
    return {
      ...days,
      ...(stretched.toList()..sort()).take(_rules['stretchDaysPerWeek'] as int),
    };
  }

  /// Montag bis Sonntag der Woche von [today]: welcher Tag aktiv war.
  List<bool> week(String today) {
    final monday = weekOf(today);
    final active = _activeIn(monday);
    return [for (var i = 0; i < 7; i++) active.contains(_plus(monday, i))];
  }

  int activeDays(String today) => _activeIn(weekOf(today)).length;

  // --- Aktive Tage --------------------------------------------------------

  /// Ein Tag mit einem Kampf oder genug Schritten. Liefert, ob er neu ist.
  bool addActive(String day) => _days.add(day);

  bool addStretch(String day) => _stretchDays.add(day);

  /// Merkt sich Tage mit genug Schritten. [steps] sind echte Tagessummen.
  bool addSteps(Map<String, int> steps) {
    var changed = false;
    for (final MapEntry(key: day, value: count) in steps.entries) {
      // Schon abgeschlossene Wochen ändern sich nicht mehr.
      if (count < stepsPerDay || day.compareTo(_open ?? '') < 0) continue;
      changed = addActive(day) || changed;
    }
    return changed;
  }

  // --- Wochen -------------------------------------------------------------

  /// Prüft die laufende Woche und liefert ihr Ziel, falls sie gerade geschafft
  /// wurde. Wartet, solange davor noch eine Woche offen ist.
  int? check(String today) {
    final week = weekOf(today);
    return goal == null || _open != week ? null : _finish(week);
  }

  /// Schließt alle Wochen vor [today] ab und prüft die laufende. Liefert die
  /// Ziele der geschafften Wochen. Erst aufrufen, wenn die Schritte der
  /// vergangenen Tage bekannt sind.
  List<int> settle(String today) {
    final current = weekOf(today);
    final done = <int>[];
    // Bei einer zurückgestellten Uhr passiert nichts.
    while (goal != null && _open!.compareTo(current) < 0) {
      final week = _open!;
      final reached = _finish(week);
      if (reached != null) {
        done.add(reached);
      } else if (_done != week && !paused && _safe != week) {
        _miss();
      }
      _open = _plus(week, 7);
      goal = nextGoal ?? goal;
      nextGoal = null;
    }
    if (goal == null) _open = current;
    _days.removeWhere((d) => d.compareTo(_open!) < 0);
    _stretchDays.removeWhere((d) => d.compareTo(_open!) < 0);
    if (check(today) case final reached?) done.add(reached);
    return done;
  }

  /// [settle] hätte etwas zu tun.
  bool isDue(String today) => (_open ?? '').compareTo(weekOf(today)) < 0;

  int? _finish(String week) {
    final need = _easy(goal!, week);
    if (paused || _done == week || _activeIn(week).length < need) return null;
    _done = week;
    _grow();
    return need;
  }

  void _grow() {
    streak++;
    total++;
    best = max(best, streak);
    if (total % logEveryWeeks == 0) logs = min(maxLogs, logs + 1);
  }

  void _miss() {
    if (streak == 0) return;
    if (logs > 0) {
      logs--;
      news.add(FireNews.saved);
      return;
    }
    final now = stage!;
    streak = now.index == 0 ? 0 : stages[now.index - 1].from;
    news.add(streak == 0 ? FireNews.out : FireNews.fell);
  }

  // --- Entscheidungen des Spielers ----------------------------------------

  /// Senken gilt sofort, erhöhen ab dem nächsten Montag.
  void setGoal(int days, String today) {
    if (!goals.contains(days)) return;
    final now = goal;
    if (now == null) {
      goal = days;
      _open = _safe = weekOf(today);
    } else if (days > now) {
      nextGoal = days;
    } else {
      goal = days;
      nextGoal = null;
    }
  }

  void pause() => paused = goal != null;

  /// Beendet die Pause. Die erste ganze Woche danach braucht nur das kleine
  /// Ziel, und die angebrochene kann nicht schaden.
  void resume(String today) {
    if (!paused) return;
    // Wochen in der Pause zählen nicht, weder so noch so.
    settle(today);
    paused = false;
    final week = _safe = weekOf(today);
    _easyUntil = week == today ? week : _plus(week, 7);
  }

  // --- Zum Ausprobieren in der Online-Testversion ---

  /// Tut so, als wäre eine Woche vorbei. Liefert ihr Ziel, falls geschafft.
  int? addTestWeek({required bool done}) {
    if (goal == null) return null;
    if (!done) {
      _miss();
      return null;
    }
    _grow();
    return goal;
  }
}
