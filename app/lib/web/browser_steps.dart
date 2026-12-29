import '../core/save_store.dart';
import '../features/steps/step_ledger.dart';
import '../features/steps/step_source.dart';

/// Ersatz für den Schrittzähler im Browser. Schritte kommen nur über [add].
class BrowserSteps implements StepLedger, StepSource {
  BrowserSteps(this._store);

  static const _area = 'test-steps';

  final SaveStore _store;

  Future<Map<String, int>> _read(String key) async {
    final data = (await _store.read(_area))?.data[key];
    return data is Map ? data.cast<String, int>() : {};
  }

  Future<void> _write(Map<String, int> days, Map<String, int> claims) =>
      _store.write(
        _area,
        SaveDocument(version: 1, data: {'days': days, 'claims': claims}),
      );

  Future<void> add(int steps) async {
    final days = await _read('days');
    final today = StepLedger.dayKey(DateTime.now());
    days[today] = (days[today] ?? 0) + steps;
    await _write(days, await _read('claims'));
  }

  @override
  Duration get retention => const Duration(days: 7);

  @override
  Future<StepAccess> access() async => StepAccess.granted;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<void> openSettings() async {}

  @override
  Future<List<int>> steps(List<DateTime> boundaries) async => [
    for (var i = 1; i < boundaries.length; i++) 0,
  ];

  @override
  Future<StepGap?> sync() async => null;

  @override
  Future<List<({String day, int steps})>> recentDays(int count) async {
    final now = DateTime.now();
    final days = await _read('days');
    return [
      for (var back = count - 1; back >= 0; back--)
        if (StepLedger.dayKey(DateTime(now.year, now.month, now.day - back))
            case final key)
          (day: key, steps: days[key] ?? 0),
    ];
  }

  @override
  Future<SaveDocument?> claim(
    String area,
    SaveDocument Function(SaveDocument? current, List<NewSteps> steps) apply,
  ) async {
    final days = await _read('days'), claims = await _read('claims');
    final fresh = [
      for (final MapEntry(key: day, value: total) in days.entries)
        if (total - (claims['$area/$day'] ?? 0) case final steps when steps > 0)
          NewSteps(day: day, alreadyUsed: total - steps, steps: steps),
    ];
    if (fresh.isEmpty) return null;
    final document = apply(await _store.read(area), fresh);
    await _store.write(area, document);
    for (final s in fresh) {
      claims['$area/${s.day}'] = s.alreadyUsed + s.steps;
    }
    await _write(days, claims);
    return document;
  }
}
