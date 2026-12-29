#!/usr/bin/env python3
"""Erzeugt Gegnerbilder mit Nano Banana (Gemini API) und macht sie appfertig.

Neuer Gegner:  bild.py --prompt mooskelprotz.txt --ausrichten --aus moosling.webp
Pose dazu:     bild.py --prompt treffer.txt --vorlage moosling.webp --aus moosling_treffer.webp

Der Schlüssel steht nie im Code. In der Cloud setzt ihn der Netzwerk-Proxy ein,
auf dem eigenen Rechner kommt er aus der Umgebungsvariable GEMINI_API_KEY.
"""

import argparse
import base64
import io
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

from PIL import Image

MODEL = "gemini-nano-banana-2.1"
URL = "https://generativelanguage.googleapis.com/v1beta/models/{}:generateContent"
SIZE = 768
MAX_BYTES = 200_000
# Pixel mit weniger Deckkraft zählen nicht zur Figur (Schleier am Rand).
ALPHA_FLOOR = 16


class BildFehler(Exception):
    """Fehler mit einer Meldung, die man ohne Blick in den Code versteht."""


def build_request(prompt, references):
    parts = [{"text": prompt}]
    for path in references:
        with Image.open(path) as image:
            buffer = io.BytesIO()
            image.convert("RGBA").save(buffer, "PNG")
        data = base64.b64encode(buffer.getvalue()).decode()
        parts.append({"inlineData": {"mimeType": "image/png", "data": data}})
    return {
        "contents": [{"role": "user", "parts": parts}],
        "generationConfig": {
            "responseModalities": ["IMAGE"],
            "imageConfig": {
                "aspectRatio": "1:1",
                "imageSize": "1K",
                "background": "TRANSPARENT",
            },
        },
    }


def call_api(body, model=MODEL):
    request = urllib.request.Request(
        URL.format(model),
        data=json.dumps(body).encode(),
        headers={
            "Content-Type": "application/json",
            # Der Platzhalter wird vom Proxy durch den echten Schlüssel ersetzt.
            "x-goog-api-key": os.environ.get("GEMINI_API_KEY", "platzhalter"),
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=180) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        text = error.read().decode(errors="replace")
        try:
            text = json.loads(text)["error"]["message"]
        except (ValueError, KeyError, TypeError):
            pass
        hint = {
            400: "Anfrage oder Schlüssel ungültig.",
            401: "Der Schlüssel fehlt oder ist falsch.",
            402: "Das Guthaben bei Google ist aufgebraucht.",
            403: "Der Schlüssel fehlt oder darf die Gemini API nicht nutzen.",
            429: "Limit erreicht oder Abrechnung noch nicht eingerichtet.",
        }.get(error.code, "Die Gemini API hat abgelehnt.")
        raise BildFehler(f"{hint} (HTTP {error.code}: {text[:400]})") from error
    except (urllib.error.URLError, TimeoutError) as error:
        raise BildFehler(f"Keine Verbindung zur Gemini API: {error}") from error


def extract_image(response):
    """Das letzte fertige Bild; Zwischenstände (thought) zählen nicht."""
    candidates = response.get("candidates") or [{}]
    parts = candidates[0].get("content", {}).get("parts", [])
    images = [p["inlineData"]["data"] for p in parts
              if "inlineData" in p and not p.get("thought")]
    if not images:
        reason = (candidates[0].get("finishReason")
                  or response.get("promptFeedback", {}).get("blockReason")
                  or "unbekannt")
        raise BildFehler(f"Es kam kein Bild zurück (Grund: {reason}).")
    return Image.open(io.BytesIO(base64.b64decode(images[-1]))).convert("RGBA")


def _solid(image):
    return image.getchannel("A").point(lambda a: 255 if a >= ALPHA_FLOOR else 0)


def finish(image, align):
    """Auf 768 x 768 bringen.

    Mit [align] füllt die Figur das Bild und steht mittig am unteren Rand. Posen
    werden nicht ausgerichtet, sonst springt die Figur beim Bildwechsel.
    """
    alpha = _solid(image)
    if alpha.histogram()[0] < image.width * image.height * 0.05:
        raise BildFehler("Der Hintergrund ist nicht durchsichtig.")
    box = alpha.getbbox()
    if box is None:
        raise BildFehler("Das Bild ist leer.")
    if align:
        figure = image.crop(box)
        side = round(max(figure.size) * 1.04)
        image = Image.new("RGBA", (side, side))
        image.paste(figure, ((side - figure.width) // 2, side - figure.height))
    elif image.width != image.height:
        raise BildFehler("Die Pose ist nicht quadratisch.")
    return image.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


def encode(image):
    for quality in (90, 80, 70, 60):
        buffer = io.BytesIO()
        image.save(buffer, "WEBP", quality=quality, method=6)
        if buffer.tell() <= MAX_BYTES:
            break
    return buffer.getvalue()


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--prompt", required=True, type=Path, help="Textdatei")
    parser.add_argument("--vorlage", action="append", default=[], type=Path,
                        help="Bild als Vorlage, mehrfach möglich")
    parser.add_argument("--aus", required=True, type=Path, help="Zieldatei (.webp)")
    parser.add_argument("--ausrichten", action="store_true",
                        help="Zuschneiden und auf den Boden stellen, nur für Grundbilder")
    parser.add_argument("--ersetzen", action="store_true",
                        help="Vorhandene Zieldatei überschreiben")
    parser.add_argument("--modell", default=MODEL)
    args = parser.parse_args(argv)

    # Alles prüfen, bevor der Aufruf Geld kostet.
    if args.aus.suffix != ".webp":
        parser.error("--aus muss auf .webp enden")
    if args.aus.exists() and not args.ersetzen:
        parser.error(f"{args.aus} gibt es schon, zum Überschreiben --ersetzen")
    try:
        body = build_request(args.prompt.read_text(encoding="utf-8"), args.vorlage)
    except OSError as error:
        parser.error(str(error))

    try:
        original = extract_image(call_api(body, args.modell))
        args.aus.parent.mkdir(parents=True, exist_ok=True)
        # Das bezahlte Original bleibt erhalten, auch wenn die Aufbereitung scheitert.
        raw = args.aus.with_suffix(".original.png")
        original.save(raw)
        data = encode(finish(original, args.ausrichten))
    except BildFehler as error:
        print(f"Fehler: {error}", file=sys.stderr)
        return 1
    args.aus.write_bytes(data)
    print(f"{args.aus} ({len(data) // 1024} KB), Original: {raw}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
