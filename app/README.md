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
| `lib/features/world/` | Karte, offene Kämpfe, Truhen. `WorldController` verbucht Schritte und speichert den Fortschritt |
| `lib/features/story/` | Etappen und Geschichte, Macke vor dem Kampf, Beutewahl aus Truhen |
| `lib/features/hero/` | Level, Ausrüstung mit Sets, Läden, Schmiede |
| `lib/features/gym/` | Gym mit eingezogenen Monstern, Wahl des Trainingspartners |
| `lib/features/fire/` | Wochenziel und Streak: das Feuer auf der Startseite und im Gym, Trophäen, Pause |
| `lib/features/stretch/` | Dehnen am Rastplatz: Seitbeuge und Hüftbeuger, je 20 Sekunden auf zwei Seiten |
| `lib/features/fitness_test/` | Einstiegstest mit Sicherheitsfragen und Messung |
| `lib/core/comic.dart` | Look „Glut und Eisen“: Farben, Schrift, Kacheln, Balken. `ember` ist die Akzentfarbe, `ink` die schwarze Kontur, `text` die Schriftfarbe |
| `lib/core/shield.dart` | Rundschild mit Fortschrittsring und Wappenschild für Zähler |
| `assets/art/`, `tool/art/` | Karte, Orte, Gegenstände, Symbole und ihre Zeichenquelle |
| `assets/enemies/` | Platz für Gegnerbilder, Namen und Maße stehen dort in der README |
| `packages/step_history/` | Eigenes Plugin für den Schrittverlauf aus Core Motion |

## So bleiben die Schritte richtig

- iOS zählt selbst mit, auch bei geschlossener App. Die App fragt beim Öffnen, beim Zurückkehren und alle 30 Sekunden nach.
- Solange die App offen ist, meldet Core Motion neue Schritte zusätzlich live. Für die laufende Stunde gilt der höhere Wert aus Verlauf und Live-Zählung.
- Antwortet iOS nicht innerhalb von 20 Sekunden, gilt der Abgleich als gescheitert. Die Startseite zeigt den Grund und den letzten gelungenen Abgleich.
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

## Das Abenteuer

Alle Spielregeln für Reise, Beute, Level und Einstufung stehen ohne Oberfläche in `content/lib/src/journey.dart`. `WorldController` lädt den Stand, ruft dort eine Methode auf und speichert ihn, immer eins nach dem anderen. `adventure_fight.dart` übergibt dem Kampf über `FightSetup` Einstufung, Ausrüstung, Trainingspartner und Level und verbucht das Ergebnis.

Jede Übung aus `exercises` gehört automatisch zum Abenteuer: Die App fragt den Test für sie nach, bietet sie vor jedem Kampf an und lässt Ausrüstung dafür als Beute zu.

Ereignisse zeigt `stops.dart`, die Hinweise `clues.dart`, die Phasen des Bosses `boss_view.dart`. Der Testbereich mit Abkürzungen (`features/home/test_tools.dart`) erscheint nur in der Online-Testversion, der Testkampf dort ändert den Spielstand nicht.

## Der Kampf

| Ordner in `lib/features/training/` | Aufgabe |
| --- | --- |
| `motion/` | Körperpunkte messen, Wiederholungen zählen. Reines Dart, übertragen aus `prototype/core/` |
| `fight/fight_session.dart` | Ablauf: aufstellen, Countdown, Runden, Pausen, Ergebnis. Rechnet mit den Regeln aus `content/` |
| `fight/` (Rest) | Bildschirm, Skelett, Zielkurve mit Takt (`pacer.dart`), Gegner groß neben dem kleinen Kamerabild |
| `fight/camera_stage.dart` | Kamerabild mit Skelett, hochkant und quer, für Kampf und Einstiegstest |
| `camera/` | Kamera und MediaPipe hinter `PoseSource` |
| `audio/` | Führungston, Klänge und Ansagen. `FightCoach` legt fest, was wann zu hören ist |

- Die Zeit im Kampf kommt nur aus den Kamerabildern. Fehlt die Sicht länger als 0,7 Sekunden, stehen Uhr und Gegner still, und die angefangene Wiederholung wird weder gewertet noch bestraft.
- Eine weitere Übung ist eine Unterklasse von `Exercise` in der Liste `exercises`.
- Liegestütze laufen quer. Die App bleibt für das System hochkant und dreht Bild und Anzeige selbst, deshalb klappt es auch mit gesperrter Bildschirmdrehung. Liegt das Handy andersherum, merkt sie das an den gestreckten Armen.
- Sit-ups laufen auch quer und nur von der Seite. Gemessen wird die Neigung des Oberkörpers. `upFirst` dreht Zielkurve, Ansage und Richtungsklänge um, weil es zuerst hoch geht. Die Lage des Handys verraten die angestellten Knie. Eine Haltungsnote gibt es nicht.
- „An der Wand“ ist in `content/data/exercises.json` mit `"camera": false` ausgeblendet, weil die Messung dafür nicht passt.
- Ohne `FightSetup` ist der Kampf ein freies Training: „Locker“, „Normal“ und „Fordernd“ ersetzen die Einstufung, Beute gibt es nicht.
- `AppDelegate.swift` übernimmt Ansagen, Ton im Lautlos-Modus und das Wachhalten des Bildschirms.

## Dehnen

`Navigator.of(context).push<bool>(StretchScreen.route())` öffnet Auswahl und Kamera und liefert `true`, wenn eine Übung auf beiden Seiten voll gehalten wurde. Belohnung und Spielstand sind Sache des Aufrufers.

`HoldTracker` misst ruhiges Halten, übertragen aus `prototype/core/hold.js` und `stretches.js`. Beim Wackeln wartet die Zeit, und mehr Tiefe bringt nichts, damit niemand über die eigene Grenze geht. Beim Hüftbeuger wird nicht geprüft, ob wirklich das andere Bein vorn ist, weil die Erkennung von der Seite die Beine verwechseln kann.

## Online-Testversion

`lib/main_web.dart` läuft mit der Kamera des Browsers. `.github/workflows/prototype.yml` veröffentlicht sie bei jeder Änderung auf `main`: nur den Kampf unter [gabandi.github.io/FitRPG/kampf](https://gabandi.github.io/FitRPG/kampf/) und das ganze Spiel unter [gabandi.github.io/FitRPG/spiel](https://gabandi.github.io/FitRPG/spiel/). Schritte gibt es im Browser nicht, dort fügt man Testschritte von Hand hinzu. Kampf, Zählung und Anzeige sind derselbe Code wie auf dem iPhone. Nur Kamera, Ton und Speicher kommen aus `lib/web/` und `web/kampf.js`, die Erkennung aus `prototype/pose.js`. In Safari gibt es keine Ansagen, weil sie dort die Kamera anhalten ([WebKit-Fehler 218815](https://bugs.webkit.org/show_bug.cgi?id=218815)).

### Raids

`features/raid/` spricht mit dem Server aus [`raid-server/`](../raid-server/README.md). `RaidLink` hält die Verbindung und schickt Treffer nach einem Funkloch noch einmal. Der Kampf ist derselbe wie im Abenteuer, nur Uhr, Leben und Ausgang kommen von allen gemeinsam. Einladungen öffnen `/spiel/?raid=CODE`. Solange `raidServer` leer ist, gibt es nur den Übungsraid mit simulierten Mitstreitern. Auf dem iPhone gibt es noch keine Raids.

## Android

Das Projekt enthält Android, aber noch keine Schrittquelle und keine Kamera für den Kampf. Die App zeigt dort „Kein Schrittzähler“. Was fehlt, steht in `packages/step_history/README.md`.
