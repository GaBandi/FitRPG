# Spielwelt (`fitness_world`)

Inhalte und Regeln der ersten Version: ein Gebiet mit 10 Orten, 8 Gegner, 26 Ausrüstungsteile mit zwei Sets, 10 Level, Kapitel 1 der Geschichte mit sieben Etappen, Beute und Einstiegstest. Reines Dart ohne Flutter-Abhängigkeit.

## Dateien

| Datei | Inhalt |
| --- | --- |
| `data/texts_de.json` | Alle Namen und Texte. Für einen anderen Stil oder eine andere Sprache reicht es, diese Datei zu ersetzen. |
| `data/area_eschental.json` | Orte, Wege, Ereignisse, Truhen, Läden |
| `data/story_eschental.json` | Etappen von Kapitel 1: Orte, Gegner, Truhen |
| `data/enemies.json`, `items.json`, `levels.json` | Gegner mit Beute, Ausrüstung, Level |
| `data/fitness_test.json`, `exercises.json` | Einstiegstest, Übungen und Varianten |
| `data/rules.json` | Alle Stellschrauben der Regeln |
| `lib/` | Laden der Daten (`WorldContent`), Rechenregeln (`WorldRules`), ein Kampf ohne Oberfläche (`Fight`), der Fortschritt eines Spielers (`Journey`) |
| `tool/sim.py` | Balancing-Simulation |

## In der App benutzen

```yaml
dependencies:
  fitness_world:
    path: ../content
```

```dart
final world = await WorldContent.load(
  (f) => rootBundle.loadString('packages/fitness_world/data/$f'),
);
final rules = WorldRules(world);
```

## Regeln, die nicht in den Daten stehen

- **Schritte:** `effectiveStepsGained(vorher, nachher)` erwartet die echten Schritte desselben Kalendertags. Der Vorrat verfällt nie. Stiefel wirken erst, wenn Schritte in Strecke umgerechnet werden.
- **Ereignisse:** `atPct` ist die Stelle auf dem Weg in Prozent. Ein Kampf unterwegs hält den Spieler nicht auf, er landet in der Liste offener Kämpfe. Nur der Wächter eines Orts (`gate`) muss besiegt sein, bevor es von dort zu neuen Orten weitergeht.
- **Neue Ereignisse** auf einem Weg immer hinten an `events` anhängen, auch wenn `atPct` kleiner ist. Spielstände merken sich Ereignisse über ihre Nummer.
- **Wege:** gelten in beide Richtungen. Beim ersten Mal kommen die festen `events`, danach ein zufälliger Gegner aus `repeatEnemies`. Truhen gibt es einmal, Läden bleiben offen.
- **Weitere Ereignisse** stehen in `encounters`: `choice` (zwei Wege), `meeting`, `rest` und `chest`. Spielstände merken sich ihre `id`, sie darf sich also nicht ändern. Alles wartet, bis der Spieler antwortet. Auf bekannten Wegen kommt zusätzlich eins aus `repeatEncounters`.
- **Entscheidung:** `bonusSteps` spart Weg, `detourSteps` ist ein Umweg, der neue Schritte vor der Wanderung verbraucht. Truhe und Hinweis eines Umwegs gibt es an seinem Ende, den Hinweis bei einem Kampf nach dem Sieg.
- **Hinweise:** Acht in `clues`, ab fünf (`needed`) erscheint der Boss an seinem Ort. Wächter und Umwege reichen dafür immer aus. Jeder weitere schwächt eine Phase ab.
- **Bossphasen:** `phases` in `enemies.json`, eine je Runde. Eine Phase endet, wenn ein Drittel des Startlebens weg ist oder die Zeit abläuft. Mit nur einer Übung wechselt in Phase 2 das Tempo.
- **Etappen:** Eine Etappe ist geschafft, wenn einer ihrer `places` erreicht und sein Wächter besiegt ist. Dann liegen ihre `chests` bereit. Das wird auch beim Laden geprüft, ältere Spielstände bekommen ihre Truhen also nachträglich.
- **Beutewahl:** Eine Truhe mit `choices` bietet bis zu drei Teile an, die noch fehlen, möglichst eins zu einem angefangenen Set. Die Wahl liegt in `Journey.offers` und wartet, bis sie getroffen ist. Wer schon alles hat, bekommt Eisen.
- **Macken:** `quirk` in `enemies.json`. `stone` lässt schnelle Wiederholungen abprallen, `guard` bestraft dieselbe Übung in zwei Runden hintereinander. `frenzy` und `heavy` beschreiben nur die Angriffswerte. Nach zwei Niederlagen (`easeAfterLosses`) lassen sich `stone` und `guard` abschwächen.
- **Sets:** `sets` in `items.json`, Boni ab zwei und drei angelegten Teilen. Sie wirken wie ein zusätzliches Ausrüstungsteil.
- **Schmiede:** offen ab dem ersten Glutstück, also nach dem Boss. Einschmelzen bringt Eisen, für Eisen und Gold gibt es fehlende Setteile (`forge` in `rules.json`).
- **Kampf:** Die App meldet gültige Wiederholungen mit `rep`, zu flache mit `miss`. Bei schlechter Sicht meldet sie nichts und ruft auch `advance` nicht auf.
- **Einstufung:** wird je Übung und Variante gespeichert. Sie misst, wie lange jemand in Bewegung bleibt, nicht die Note. Sonst bekäme man für unsauberes Üben leichtere Gegner. Nach oben ändert sie sich nur durch einen neuen Test, den der Spieler freiwillig macht.
- **Freundschaft:** Jeder Sieg bringt Punkte, ein sauberer doppelt so viele (`friendship` in `rules.json`). Danach zieht der Gegner ins Gym ein. Wer kein `partner` in `enemies.json` hat, zieht nicht ein, zurzeit der Boss.
- **Trainingspartner:** Nur einer ist aktiv. Sein Bonus wirkt wie ein Ausrüstungsteil (`Journey.boosts`) und zählt damit in die Obergrenze für Schaden. Seine Stufe steigt mit gemeinsamen Kämpfen, auch verlorenen, aber nicht bei sofortigem Rückzug.
- **Wochenziel und Feuer:** Eine Woche geht von Montag bis Sonntag (`weekFire` in `rules.json`, Logik in `week_fire.dart`). Ein Kampf oder 6.000 echte Schritte machen einen Tag aktiv, Dehnen an höchstens einem Tag pro Woche. Eine geschaffte Woche lässt das Feuer wachsen und bringt eine Truhe `wochentruhe_<Ziel>`. Eine verpasste kostet ein Holzscheit, ohne Holzscheit fällt das Feuer eine Stufe. `updateWeek` schließt vergangene Wochen ab und darf erst laufen, wenn die Schritte abgeglichen sind.
- **Rückzug:** Der Gegner behält seinen Schaden (`enemyLifeNextTime`). Es geht nichts verloren.

## Prüfen

```sh
cd content
dart test
python3 tool/sim.py 1000
```

Die Simulation spielt die ganze Reise mit fünf angenommenen Fitnessprofilen durch. Umfang und Haltung der Profile orientieren sich an den ersten Messungen des Kamera-Prototyps (sieben Videos), die Ausdauer ist geschätzt. `sim.py` bildet die Regeln noch einmal in Python nach: Wer Formeln in `lib/` ändert, muss sie dort mitändern.
