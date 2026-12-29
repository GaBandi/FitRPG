import 'package:flutter/services.dart';
import 'package:step_history/step_history.dart';

export 'package:step_history/step_history.dart' show StepAccess;

/// Woher die Schritte kommen. In Tests durch eine Attrappe ersetzbar.
abstract interface class StepSource {
  /// So weit reicht der Verlauf des Betriebssystems zurück.
  Duration get retention;

  Future<StepAccess> access();

  /// Schritte je Abschnitt zwischen zwei benachbarten Zeitpunkten.
  ///
  /// Beim allerersten Aufruf fragt das Betriebssystem nach der Erlaubnis.
  /// Wirft bei jedem Fehler, statt 0 zu melden.
  Future<List<int>> steps(List<DateTime> boundaries);

  Future<void> openSettings();
}

/// Verlauf des Betriebssystems, auf dem iPhone aus Core Motion.
class PlatformStepSource implements StepSource {
  final _api = StepHistoryApi();

  /// Core Motion hebt sieben Tage auf.
  @override
  Duration get retention => const Duration(days: 7);

  @override
  Future<StepAccess> access() async {
    try {
      return await _api.access();
    } on PlatformException catch (error) {
      // Auf Plattformen ohne Umsetzung (derzeit Android) fehlt der Kanal.
      if (error.code == 'channel-error') return StepAccess.unavailable;
      rethrow;
    }
  }

  @override
  Future<List<int>> steps(List<DateTime> boundaries) =>
      _api.steps([for (final time in boundaries) time.millisecondsSinceEpoch]);

  @override
  Future<void> openSettings() => _api.openSettings();
}
