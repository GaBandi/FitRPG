# Fitness RPG: App

Flutter-App, iPhone zuerst. Der Weg aufs iPhone ohne Mac steht in [docs/iphone-installieren.md](docs/iphone-installieren.md).

## Entwickeln

Flutter 3.50.4 installieren, dann in diesem Ordner:

```
flutter pub get
dart run tool/fetch_pose_model.dart   # Pose-Modell von Google, nicht im Repository
(cd packages/step_history && flutter pub get)
flutter analyze
flutter test
```

Der Workflow `.github/workflows/app.yml` macht dasselbe bei jedem Pull Request und baut zusätzlich die iPhone-App.

## Aufbau

| Ordner | Inhalt |
| --- | --- |
| `lib/core/` | Datenbank, Spielstand, Sicherung |
| `lib/features/steps/` | Schritte abgleichen, verbuchen, anzeigen |
| `lib/features/home/`, `settings/` | Startseite, Export und Import |
| `lib/features/training/` | Der Kampf vor der Kamera, Einstieg `TrainingScreen` |
| `lib/features/world/` | Platz für Karte, Gegner und Ausrüstung, Einstieg `WorldScreen` |
| `packages/step_history/` | Eigenes Plugin für den Schrittverlauf aus Core Motion |

## So bleiben die Schritte richtig

- iOS zählt selbst mit, auch bei geschlossener App. Die App fragt beim Öffnen, beim Zurückkehren und alle 30 Sekunden nach.
- Jede Stunde hat genau eine Zeile in `step_hours`. Jeder Abgleich liest mindestens die letzten 24 Stunden erneut und behält den höheren Wert. Mehrfaches Abgleichen zählt deshalb nie doppelt.
- Schlägt eine Abfrage fehl, wird nichts gespeichert, und der nächste Abgleich holt den Zeitraum nach.
- iOS hebt Schritte nur [sieben Tage](https://developer.apple.com/documentation/coremotion/cmpedometer/querypedometerdata(from:to:withhandler:)) auf. War die App länger zu, nennt die Startseite die Lücke.

Core Motion statt HealthKit: Es braucht nur eine einfache Erlaubnis und meldet eine Ablehnung ehrlich, HealthKit zeigt sie als 0 Schritte. Der Nachteil ist, dass Schritte der Apple Watch fehlen. Eine zweite Quelle lässt sich hinter `StepSource` ergänzen.

## Schritte und Spielstand in einem Bereich nutzen

```dart
final document = await ref.read(stepLedgerProvider).claim('world', (current, steps) {
  // Für jeden Tag: day, alreadyUsed (für die Tagesgrenze) und steps (neu).
  return SaveDocument(version: 1, data: ...);
});
```

`claim` gibt jedem Bereich jeden Schritt genau einmal und speichert den neuen Stand im selben Zug. Sonstige Änderungen laufen über `saveStoreProvider`. Nach einem Import müssen Provider, die Spielstände zwischenspeichern, neu laden.

## Der Kampf

| Ordner in `lib/features/training/` | Aufgabe |
| --- | --- |
| `motion/` | Körperpunkte messen, Wiederholungen zählen. Reines Dart, übertragen aus `prototype/core/` |
| `fight/fight_session.dart` | Ablauf: aufstellen, Countdown, Runden, Pausen, Ergebnis. Rechnet mit den Regeln aus `content/` |
| `fight/` (Rest) | Bildschirm, Skelett, Zielkurve, Gegner |
| `camera/` | Kamera und MediaPipe hinter `PoseSource` |
| `audio/` | Führungston, Klänge und Ansagen. `FightCoach` legt fest, was wann zu hören ist |

- Die Zeit im Kampf kommt nur aus den Kamerabildern. Fehlt die Sicht länger als 0,7 Sekunden, stehen Uhr und Gegner still, und die angefangene Wiederholung wird weder gewertet noch bestraft.
- Eine weitere Übung braucht eine Unterklasse von `Exercise`, die `TrainingScreen` an `FightScreen` übergibt.
- „Locker“, „Normal“ und „Fordernd“ ersetzen die Einstufung, bis es den Einstiegstest gibt.
- Erfahrung, Gold und Beute vergibt der Kampf noch nicht.
- `AppDelegate.swift` übernimmt Ansagen, Ton im Lautlos-Modus und das Wachhalten des Bildschirms.

## Online-Testversion

`lib/main_web.dart` zeigt nur den Kampf und läuft mit der Kamera des Browsers. `.github/workflows/prototype.yml` veröffentlicht ihn bei jeder Änderung auf `main` unter [gabandi.github.io/FitRPG/kampf](https://gabandi.github.io/FitRPG/kampf/). Kampf, Zählung und Anzeige sind derselbe Code wie auf dem iPhone. Nur Kamera, Ton und Speicher kommen aus `lib/web/` und `web/kampf.js`, die Erkennung aus `prototype/pose.js`. In Safari gibt es keine Ansagen, weil sie dort die Kamera anhalten ([WebKit-Fehler 218815](https://bugs.webkit.org/show_bug.cgi?id=218815)).

## Android

Das Projekt enthält Android, aber noch keine Schrittquelle und keine Kamera für den Kampf. Die App zeigt dort „Kein Schrittzähler“. Was fehlt, steht in `packages/step_history/README.md`.
