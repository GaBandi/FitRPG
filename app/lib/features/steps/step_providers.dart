import 'dart:async';

import 'package:flutter/services.dart';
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
    this.syncedAt,
    this.syncFailed = false,
    this.failure,
  });

  final StepAccess access;

  /// Die letzten sieben Tage, heute zuletzt.
  final List<({String day, int steps})> week;

  /// Verlorener Zeitraum, bis die Person den Hinweis schließt.
  final StepGap? gap;

  /// Letzter gelungener Abgleich seit dem Start der App.
  final DateTime? syncedAt;

  /// Der letzte Abgleich schlug fehl. Die Schritte sind nicht verloren.
  final bool syncFailed;

  /// Technischer Grund dafür, damit er sich melden lässt.
  final String? failure;

  int get today => week.last.steps;
}

final stepsProvider = AsyncNotifierProvider<StepsController, StepsState>(
  StepsController.new,
);

class StepsController extends AsyncNotifier<StepsState> {
  /// Beim Gehen kommen alle paar Sekunden Meldungen. So oft muss niemand
  /// einen ganzen Tag abgleichen, den Rest holt der regelmäßige Abgleich.
  static const _pause = Duration(seconds: 5);

  StepGap? _gap;
  DateTime? _syncedAt;

  @override
  Future<StepsState> build() {
    final sinceRefresh = Stopwatch();
    final changes = ref.read(stepSourceProvider).changes.listen((_) {
      if (sinceRefresh.isRunning && sinceRefresh.elapsed < _pause) return;
      sinceRefresh
        ..reset()
        ..start();
      unawaited(refresh());
    });
    ref.onDispose(changes.cancel);
    return _load();
  }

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
        syncedAt: current.syncedAt,
        syncFailed: current.syncFailed,
        failure: current.failure,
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
    String? failure;
    if (access == StepAccess.granted ||
        (ask && access == StepAccess.notDetermined)) {
      try {
        _gap = await ledger.sync() ?? _gap;
        _syncedAt = DateTime.now();
      } catch (error) {
        failed = true;
        failure = switch (error) {
          TimeoutException() => 'Das iPhone hat nicht geantwortet.',
          PlatformException(:final code, :final message) => '$code: $message',
          _ => '$error',
        };
      }
      access = await source.access();
      // Ein abgelehnter Dialog ist kein technischer Fehler.
      if (access != StepAccess.granted) failed = false;
    }
    return StepsState(
      access: access,
      week: await ledger.recentDays(7),
      gap: _gap,
      syncedAt: _syncedAt,
      syncFailed: failed,
      failure: failure,
    );
  }
}
