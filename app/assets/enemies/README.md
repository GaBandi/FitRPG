# Gegnerbilder

Hier liegen die Bilder der Gegner. Die App nimmt sie von selbst, sobald es sie gibt, und leiht sich bis dahin eines der vorhandenen in anderer Farbe (`_borrowed` in `enemy_art.dart`).

| Datei | Wann |
| --- | --- |
| `<id>.png` oder `<id>.webp` | Im Kampf und in der Vorschau |
| `<id>_angriff.png` oder `.webp` | Beim Ausholen und Zuschlagen, freiwillig. Gleiche Größe und Position wie das normale Bild. |
| `<id>_treffer.png` oder `.webp` | Kurz nach jedem Treffer, freiwillig. Gleiche Größe und Position wie das normale Bild, nur Gesicht und Haltung anders. |
| `<id>_besiegt.png` oder `.webp` | Nach dem Sieg, freiwillig. Sonst kippt das normale Bild grau um. |

`<id>` ist die Kennung aus `content/data/enemies.json`: `moosling`, `beinhard`, `dornwolf`, `muskelkater`, `plankenstein`, `knochenwaechter`, `steintroll`, `hohlkoenig`. Sie bleibt auch gleich, wenn der Gegner anders heißt.

Atmen, Ausholen, Zuschlagen, Wackeln, Zurückstoßen und Spott macht die App selbst aus dem normalen Bild (`EnemyArt`).

Quadratisch, durchsichtiger Hintergrund, Blick nach links, 768 × 768 Pixel, Figur ganz im Bild und mit den Füßen am unteren Rand. Möglichst unter 200 KB je Bild.
