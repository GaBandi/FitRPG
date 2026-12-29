import base64
import contextlib
import io
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from PIL import Image, ImageDraw

import bild


def figure(background=(0, 0, 0, 0)):
    image = Image.new("RGBA", (1024, 1024), background)
    ImageDraw.Draw(image).rectangle((400, 200, 599, 799), fill=(200, 40, 40, 255))
    return image


def part(image, **extra):
    buffer = io.BytesIO()
    image.save(buffer, "PNG")
    data = base64.b64encode(buffer.getvalue()).decode()
    return {"inlineData": {"mimeType": "image/png", "data": data}, **extra}


def answer(*parts):
    return {"candidates": [{"content": {"parts": list(parts)}}]}


class BildTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        self.prompt = self.folder / "p.txt"
        self.prompt.write_text("Ein Moosball", encoding="utf-8")
        self.out = self.folder / "moosling.webp"

    def run_main(self, response, *extra):
        with (mock.patch.object(bild, "call_api", return_value=response) as call,
              contextlib.redirect_stdout(io.StringIO()),
              contextlib.redirect_stderr(io.StringIO())):
            code = bild.main(["--prompt", str(self.prompt),
                              "--aus", str(self.out), *extra])
        return code, call

    def test_new_enemy_stands_on_the_ground(self):
        code, _ = self.run_main(answer(part(figure())), "--ausrichten")
        self.assertEqual(code, 0)
        with Image.open(self.out) as image:
            self.assertEqual(image.size, (768, 768))
            left, top, right, bottom = image.getchannel("A").point(
                lambda a: 255 if a > 128 else 0).getbbox()
        self.assertGreaterEqual(bottom, 766)
        self.assertGreater(top, 10)
        self.assertAlmostEqual(left, 768 - right, delta=2)

    def test_pose_keeps_position_and_sends_reference(self):
        reference = self.folder / "ref.webp"
        figure().save(reference)
        code, call = self.run_main(answer(part(figure())), "--vorlage", str(reference))
        self.assertEqual(code, 0)
        self.assertEqual(len(call.call_args.args[0]["contents"][0]["parts"]), 2)
        with Image.open(self.out) as image:
            box = image.getchannel("A").point(lambda a: 255 if a > 128 else 0).getbbox()
        for actual, expected in zip(box, (300, 150, 450, 600)):
            self.assertAlmostEqual(actual, expected, delta=2)

    def test_skips_draft_images(self):
        draft = Image.new("RGBA", (8, 8))
        image = bild.extract_image(answer(part(figure()), part(draft, thought=True)))
        self.assertEqual(image.size, (1024, 1024))

    def test_opaque_background_fails_but_keeps_original(self):
        code, _ = self.run_main(answer(part(figure((255, 255, 255, 255)))))
        self.assertEqual(code, 1)
        self.assertFalse(self.out.exists())
        self.assertTrue((self.folder / "moosling.original.png").exists())

    def test_no_image_names_the_reason(self):
        with self.assertRaisesRegex(bild.BildFehler, "SAFETY"):
            bild.extract_image({"candidates": [{"finishReason": "SAFETY"}]})

    def test_existing_file_is_kept_without_paid_call(self):
        self.out.write_bytes(b"alt")
        with self.assertRaises(SystemExit):
            self.run_main(answer(part(figure())))
        self.assertEqual(self.out.read_bytes(), b"alt")


if __name__ == "__main__":
    unittest.main()
