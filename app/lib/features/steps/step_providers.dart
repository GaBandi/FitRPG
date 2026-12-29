import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'step_ledger.dart';
import 'step_source.dart';

final stepSourceProvider = Provider<StepSource>((ref) => PlatformStepSource());

final stepLedgerProvider = Provider(
  (ref) =>
      StepLedger(ref.watch(databaseProvider), ref.watch(stepSourceProvider)),
);

class StepsState {
  const StepsState({
    required this.access,
    required this.week,
    this.gap,
    this.syncFailed = false,
  });

  final StepAccess access;

  /// Die letzten sieben Tage, heute zuletzt.
  final List<({String day, int steps})> week;

  /// Verlorener Zeitraum, bis die Person den Hinweis schließt.
  final StepGap? gap;

  /// Der letzte Abgleich schlug fehl. Die Schritte sind nicht verloren.
  final bool syncFailed;

  int get today => week.last.steps;
}

final stepsProvider = AsyncNotifierProvider<StepsController, StepsState>(
  StepsController.new,
);

class StepsController extends AsyncNotifier<StepsState> {
  StepGap? _gap;

  @override
  Future<StepsState> build() => _load();

  /// Gleicht ab, sofern die Erlaubnis schon erteilt ist.
  Future<void> refresh() => _update(ask: false);

  /// Wie [refresh], löst aber bei Bedarf den Erlaubnis-Dialog aus.
  Future<void> connect() => _update(ask: true);

  void dismissGap() {
    _gap = null;
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      StepsState(
        access: current.access,
        week: current.week,
        syncFailed: current.syncFailed,
      ),
    );
  }

  Future<void> _update({required bool ask}) async {
    final next = await AsyncValue.guard(() => _load(ask: ask));
    if (ref.mounted) state = next;
  }

  Future<StepsState> _load({bool ask = false}) async {
    final source = ref.read(stepSourceProvider);
    final ledger = ref.read(stepLedgerProvider);

    var access = await source.access();
    var failed = false;
    if (access == StepAccess.granted ||
        (ask && access == StepAccess.notDetermined)) {
      try {
        _gap = await ledger.sync() ?? _gap;
      } on Exception {
        failed = true;
      }
      access = await source.access();
      // Ein abgelehnter Dialog ist kein technischer Fehler.
      if (access != StepAccess.granted) failed = false;
    }
    return StepsState(
      access: access,
      week: await ledger.recentDays(7),
      gap: _gap,
      syncFailed: failed,
    );
  }
}
