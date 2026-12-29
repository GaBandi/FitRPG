# Gegnerbilder

Hier liegen die Bilder der Gegner. Die App nimmt sie von selbst, sobald es sie gibt, und zeigt bis dahin eine einfache Zeichnung.

| Datei | Wann |
| --- | --- |
| `<id>.png` oder `<id>.webp` | Im Kampf und in der Vorschau |
| `<id>_besiegt.png` oder `.webp` | Nach dem Sieg, freiwillig. Sonst kippt das normale Bild grau um. |

`<id>` ist die Kennung aus `content/data/enemies.json`: `moosling`, `beinhard`, `dornwolf`, `muskelkater`, `plankenstein`, `knochenwaechter`, `steintroll`, `hohlkoenig`. Sie bleibt auch gleich, wenn der Gegner anders heißt.

Quadratisch, durchsichtiger Hintergrund, 768 × 768 Pixel, Figur ganz im Bild und mit den Füßen am unteren Rand. Möglichst unter 200 KB je Bild.
