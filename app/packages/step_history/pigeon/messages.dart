import 'package:pigeon/pigeon.dart';

// Nach Änderungen neu erzeugen: dart run pigeon --input pigeon/messages.dart
@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'step_history',
    swiftOut: 'ios/step_history/Sources/step_history/Messages.g.swift',
  ),
)
enum StepAccess {
  /// Das Gerät oder die Plattform liefert keinen Schrittverlauf.
  unavailable,

  /// Die Person wurde noch nicht gefragt. Die erste Abfrage öffnet den Dialog.
  notDetermined,

  /// Abgelehnt oder durch Geräteeinstellungen gesperrt.
  denied,

  granted,
}

@HostApi()
abstract class StepHistoryApi {
  StepAccess access();

  /// Schritte je Abschnitt `[boundaries[i], boundaries[i + 1])`.
  ///
  /// Zeiten sind Millisekunden seit 1970 (UTC). Schlägt ein Abschnitt fehl,
  /// schlägt der ganze Aufruf fehl, damit ein Fehler nie wie "0 Schritte"
  /// aussieht. Der erste erfolgreiche Aufruf startet die Live-Meldungen von
  /// [StepHistoryEvents].
  @async
  List<int> steps(List<int> boundaries);

  /// Öffnet die Einstellungen dieser App.
  void openSettings();
}

@FlutterApi()
abstract class StepHistoryEvents {
  /// Es sind neue Schritte da. Kommt nur, solange die App im Vordergrund ist.
  void onStepsChanged();
}
