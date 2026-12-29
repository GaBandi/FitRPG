# Gegnerbilder mit Nano Banana

`bild.py` schickt einen Prompt an Googles Bildmodell Nano Banana 2.1 und legt das Ergebnis so ab, wie die App es braucht: 768 × 768 Pixel, durchsichtiger Hintergrund, WebP unter 200 KB. Es braucht Python 3.10 oder neuer und Pillow.

```sh
# Grundbild: wird zugeschnitten und auf den unteren Rand gestellt
python3 tools/gegnerbilder/bild.py --prompt prompt.txt --ausrichten --aus /tmp/gegner/moosling.webp

# Pose: das Grundbild ist die Vorlage, Größe und Position bleiben
python3 tools/gegnerbilder/bild.py --prompt treffer.txt --vorlage /tmp/gegner/moosling.webp --aus /tmp/gegner/moosling_treffer.webp
```

Erst ansehen, dann nach `app/assets/enemies/` kopieren. Neben jedem Bild liegt das Original als `.original.png`, das nicht ins Repository gehört.

## Zugang

Der Schlüssel kommt aus [Google AI Studio](https://aistudio.google.com/apikey) und gehört nie ins Repository.

- **Claude-Cloud:** in der Cloud-Umgebung als Network Secret für den Host `generativelanguage.googleapis.com` mit dem Header `x-goog-api-key`. Der Proxy setzt ihn ein, das Skript sieht ihn nie.
- **Eigener Rechner:** als Umgebungsvariable `GEMINI_API_KEY`.

Die Bildmodelle haben kein kostenloses Kontingent. Ein Bild in 1K kostet rund 0,034 US-Dollar, siehe [Preisliste](https://ai.google.dev/gemini-api/docs/pricing) (Stand Oktober 2026).

## Tests

```sh
cd tools/gegnerbilder && python3 -m unittest
```
