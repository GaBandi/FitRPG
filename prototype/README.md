# Kamera-Prototyp (Phase 1)

Web-App für iPhone (Safari) und Android (Chrome): Live-Kamera mit Skelett, zählt Kniebeugen und Liegestütze, bewertet jede Wiederholung nach Umfang, Tempo und Haltung und misst im Dehnmodus, wie ruhig eine Position gehalten wird. Das Kamerabild verlässt das Gerät nicht.

## Starten

```sh
npm run setup   # lädt MediaPipe, die Pose-Modelle und die Schriften nach vendor/ (nicht im Repository)
npm test        # Zählung und Bewertung mit künstlichen Bewegungen
npm start       # http://localhost:8080, Kamera nur über localhost oder HTTPS
```

## Öffentliche Webseite

`.github/workflows/prototype.yml` testet den Prototyp und stellt ihn bei jeder Änderung auf `main` über GitHub Pages bereit: https://gabandi.github.io/FitRPG/

Dort läuft er in jedem aktuellen Browser ohne Konto. Die Seite lädt nichts von anderen Servern nach und schickt nichts ab. Testdaten lassen sich nur als Datei teilen.

## Aufbau

| Datei | Aufgabe |
| --- | --- |
| `core/geometry.js` | Winkel und Neigung aus Körperpunkten |
| `core/exercises.js` | Messung und Schwellen je Übung |
| `core/tracker.js` | Zustände, Zählung, Umgang mit schlechter Sicht |
| `core/stretches.js` | Messung, Schwellen und Texte je Dehnübung |
| `core/hold.js` | ruhiges Halten, Seitenwechsel, Atemvorgabe |
| `core/scoring.js` | Note, Schaden, Kombo |
| `core/tones.js` | Klänge in drei Klangfarben, `npm run tones` schreibt sie als WAV-Dateien |
| `core/pacer.js` | Takt: kündigt Runter und Hoch vorher an, ohne Einfluss auf die Note |
| `core/demo.js` | künstlicher Körper für Menü und Tests |
| `view.js` | Bildlage: dreht Kamerabild und Oberfläche bei gesperrter Bildschirmdrehung |
| `pose.js` | MediaPipe, liefert nur Körperpunkte |
| `app.js`, `draw.js`, `sound.js`, `recorder.js` | Oberfläche |

`core/` kennt weder Kamera noch Browser und bekommt die Zeit von außen. Es lässt sich so nach Dart übertragen und mit aufgezeichneten Körperpunkten testen.

## Was `RepTracker.update(t, pose, aspect)` meldet

- `ready`: Startposition erkannt
- `start`: Bewegung beginnt
- `rep`: gültige Wiederholung mit `seconds`, `note` (0 bis 100), `tier`, `range`, `tempo`, `posture`, `damage`
- `shallow`: zu flach, kein Treffer, bricht die Kombo
- `aborted`: Sicht verloren, wird weder gewertet noch bestraft
- `paused`: niemand oder zu wenig im Bild

## Messung

- **Beugung** ist das Mittel aus Bildwinkel und Raumwinkel. Der Bildwinkel ist genauer, der Raumwinkel verträgt schräge Kameras. Die besser sichtbare Körperseite zählt deutlich mehr.
- **Füße** müssen bei Kniebeugen nicht im Bild sein. Fehlen sie, wird der Kniewinkel aus der Neigung des Oberschenkels geschätzt.
- **Liegestütze** brauchen nur Schultern, Ellbogen und Hände. Hände dürfen bis 15 % der Bildbreite über den Rand ragen, Hüfte und Beine dürfen fehlen, dann entfällt nur die Haltung. Von vorn zählt neben dem Ellbogenwinkel zu 60 % die Höhe der Schulter über der Hand, weil der Ellbogen dort oft verdeckt ist.
- **Umfang**: volle Punkte ab 95° Kniewinkel oder 90° Ellbogenwinkel, Treffer ab 60 % des Wegs. Wer oben nicht ausstreckt, verliert Umfang.
- **Tempo**: 0 Punkte bei 1 Sekunde, volle Punkte ab 5 Sekunden. Pausen unten zählen höchstens 1 Sekunde.
- **Haltung**: beim Liegestütz die Linie Schulter, Hüfte, Knöchel (auf Knien bis zum Knie), bei der Kniebeuge Vorlage und von vorn die Knieposition. Ist sie nicht messbar, zählen nur Umfang und Tempo.

## Dehnmodus

Zum Testen gibt es Seitbeuge (von vorn) und Hüftbeuger im Ausfallschritt (von der Seite), je 20 Sekunden auf zwei Seiten.

- Der Kreis läuft, wenn die Position stimmt und sich die Haltung 0,8 Sekunden lang um höchstens 6° ändert. Beim Wackeln, Verlassen der Position oder bei fehlender Sicht wartet er und springt nie zurück.
- **Ruhe** ist der Anteil der ruhigen Zeit in der Position. Mehr Tiefe bringt nichts, damit niemand über die eigene Grenze geht.
- Bei der Seitbeuge muss die zweite Seite die andere Richtung sein. Beim Hüftbeuger verwechselt die Erkennung von der Seite leicht die Beine. Dort reicht es, die Position zu verlassen und neu einzunehmen. Ob wirklich das andere Bein vorn ist, wird nicht geprüft.
- Vorn ist das Bein mit dem aufrechteren Unterschenkel. Das hängt nicht davon ab, welches Bein die Erkennung links nennt.
- Geführt wird mit Tönen und Anzeige, ohne Sprachausgabe, weil sie in Safari die Kamera anhält.

Die Schwellen sind Startwerte und noch nicht mit echten Dehnungen abgeglichen.

## Quermodus

Unter „Bild“ wählbar, für Liegestütze voreingestellt. Dreht sich der Bildschirm mit, passt sich nur die Aufteilung an. Ist die Bildschirmdrehung gesperrt, dreht die App Kamerabild und Oberfläche selbst. Ansage und Zielkurve füllen quer die ganze Bildhöhe, damit sie vom Boden aus lesbar sind. Die richtige Seite erkennt sie an den gestreckten Armen in der Stützposition, sonst hilft der Knopf „Drehen“. Die Kamera läuft im Format 4:3, weil 16:9 hochkant links und rechts Bild abschneidet.

## Bisher geprüft

Sieben frei verfügbare Übungsvideos (seitlich, schräg, frontal): Alle 49 vollständig gezeigten Wiederholungen wurden gezählt, 32 Liegestütze und 17 Kniebeugen, ohne Fehlzählung. Mit unten abgeschnittenem Bild, also ohne Füße, wurden ebenfalls alle 17 Kniebeugen gezählt, die Noten weichen um höchstens 5 Punkte ab. Liegestütze mit abgeschnittener Hüfte oder abgeschnittenen Beinen wurden ebenfalls vollständig gezählt (36 von 36). Die Schwellen wurden an denselben Videos eingestellt, das ist also kein unabhängiger Test. Dafür gibt es in der App „Testdaten speichern“.
