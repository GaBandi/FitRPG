# Fitness RPG: App

Flutter-App, iPhone zuerst. Der Weg aufs iPhone ohne Mac steht in [docs/iphone-installieren.md](docs/iphone-installieren.md).

## Entwickeln

Flutter 3.50.4 installieren, dann in diesem Ordner:

```
flutter pub get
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
| `lib/features/training/` | Platz für Kamera, Zählung und Bewertung, Einstieg `TrainingScreen` |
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

## Android

Das Projekt enthält Android, aber noch keine Schrittquelle. Die App zeigt dort „Kein Schrittzähler“. Was fehlt, steht in `packages/step_history/README.md`.
