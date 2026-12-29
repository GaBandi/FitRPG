# Karte, Orte, Gegenstände und Symbole

Selbst gezeichnet, Quelle in `tool/art/`. Neu erzeugen: `node tool/art/render.mjs [Name …]`.

Zum Austauschen einfach eine Datei mit demselben Namen ablegen, als `.webp` oder `.png`, und die alte löschen. Fehlt ein Bild, zeigt die App ein einfaches Symbol. Danach `render.mjs` nur noch mit Namen aufrufen, sonst überschreibt es das neue Bild.

| Datei | Bild | Format |
| --- | --- | --- |
| `map_eschental` | Landschaft ohne Orte und Wege, die zeichnet die App darüber | 1200 × 1500, ohne Transparenz |
| `scene_gym` | Kopfbild im Gym | 1200 × 480, ohne Transparenz |
| `place_<Art>` | Ort auf der Karte, Art aus `kind` in `area_eschental.json`; `place_unknown` für unbekannte Orte | quadratisch, durchsichtig, Fuß am unteren Rand |
| `item_<id>` | Gegenstand aus `items.json` | quadratisch, durchsichtig |
| `hero`, `guard` | Spielfigur und Zeichen für einen Wächter auf der Karte | quadratisch, durchsichtig |
| `chest`, `purse`, `choice`, `rest`, `meeting`, `clue`, `gym`, `test` | Symbole auf Start- und Kartenseite | quadratisch, durchsichtig |

Quadratische Bilder ab 256 × 256 Pixel, dunkle Kontur, wenige Details. Stil: neutrales Eisengrau, Glut (#FF7A3C) als einziger Akzent, Gold nur für Belohnungen, Violett nur für epische Gegenstände. Verlauf und Glutkante ergänzt `render.mjs` von selbst.
