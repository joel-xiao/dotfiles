"""Run with the Python interpreter used by ranger: python3 -m unittest discover -s ranger/tests."""
import base64
import contextlib
import importlib.util
import io
import os
from pathlib import Path
import struct
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("ghostty_images", ROOT / "plugins/ghostty_images.py")
plugin = importlib.util.module_from_spec(spec)
spec.loader.exec_module(plugin)


class GhosttyPreviewTest(unittest.TestCase):
    def initialize(self, geometry=(24, 80, 800, 480), term_program="ghostty"):
        display = plugin.GhosttyKittyImageDisplayer()
        with patch.dict(os.environ, {"TERM_PROGRAM": term_program, "TERM": "xterm-256color"}, clear=True):
            with patch.object(plugin.fcntl, "ioctl", return_value=struct.pack("HHHH", *geometry)):
                display._late_init()
        return display

    def assert_direct_transmission(self, term_program):
        display = self.initialize(term_program=term_program)
        self.assertTrue(display.stream)
        self.assertEqual((display.pix_row, display.pix_col), (10, 20))
        self.assertFalse(display.needs_late_init)
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "image.png"
            Image.frombytes("RGBA", (32, 16), os.urandom(32 * 16 * 4)).save(path)
            display.stdbout = io.BytesIO()
            display.stdbin = None  # must never read from curses stdin
            with patch.object(plugin, "temporarily_moved_cursor", return_value=contextlib.nullcontext()):
                with patch("ranger.ext.img_display.NamedTemporaryFile", side_effect=AssertionError("no file transfer")):
                    with patch.dict(os.environ, {"TERM_PROGRAM": term_program}):
                        display.draw(str(path), 0, 0, 20, 10)
            command = display.stdbout.getvalue()
            self.assertIn(b"t=d", command)
            self.assertIn(b"f=100", command)
            self.assertIn(b"q=2", command)
            self.assertIn(b"C=1", command)
            chunks = command.split(b"\x1b_G")[1:]
            payload = b"".join(chunk.split(b";", 1)[1].split(b"\x1b\\", 1)[0] for chunk in chunks)
            with Image.open(io.BytesIO(base64.b64decode(payload))) as preview:
                self.assertEqual(preview.size, (32, 16))
                self.assertEqual(preview.format, "PNG")
            with patch.dict(os.environ, {"TERM_PROGRAM": term_program}):
                display.quit()
            self.assertEqual(display.image_id, 0)

    def test_ghostty_with_real_term_and_direct_transmission(self):
        self.assert_direct_transmission("ghostty")

    def test_wezterm_with_real_term_and_direct_transmission(self):
        self.assert_direct_transmission("WezTerm")

    def test_missing_pixel_dimensions(self):
        display = self.initialize((24, 80, 0, 0))
        self.assertEqual((display.pix_row, display.pix_col), (8, 16))

    def test_other_terminals_keep_stock_backend(self):
        with patch.dict(os.environ, {"TERM_PROGRAM": "kitty"}, clear=True):
            with patch.object(plugin.KittyImageDisplayer, "_late_init") as original:
                plugin.GhosttyKittyImageDisplayer()._late_init()
                original.assert_called_once()

    def test_tmux_fails_explicitly(self):
        for term_program in ("ghostty", "WezTerm"):
            with self.subTest(term_program=term_program):
                with patch.dict(os.environ, {"TERM_PROGRAM": term_program, "TMUX": "session"}, clear=True):
                    with self.assertRaises(plugin.ImgDisplayUnsupportedException):
                        plugin.GhosttyKittyImageDisplayer()._late_init()


class ScopeTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="ranger preview ")
        self.addCleanup(self.temp.cleanup)
        self.directory = Path(self.temp.name)
        self.cache = self.directory / "cached image"

    def run_scope(self, path, enabled="True"):
        return subprocess.run([str(ROOT / "scope.sh"), str(path), "80", "24", str(self.cache), enabled],
                              capture_output=True, text=True, env={**os.environ, "TERM": "xterm-256color"})

    def test_png_and_jpeg(self):
        for extension in ("png", "jpg"):
            path = self.directory / ("test image." + extension)
            Image.new("RGB", (32, 16), "red").save(path)
            result = self.run_scope(path)
            self.assertEqual(result.returncode, 7, result.stderr)

    def test_svg_is_rasterized(self):
        path = self.directory / "vector image.SVG"
        path.write_text('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="32"><rect width="64" height="32" fill="red"/></svg>')
        result = self.run_scope(path)
        self.assertEqual(result.returncode, 6, result.stderr)
        with Image.open(self.cache) as image:
            self.assertEqual(image.format, "PNG")
            self.assertGreater(image.width, 0)

    def test_rotated_jpeg(self):
        path = self.directory / "rotated.jpg"
        image = Image.new("RGB", (32, 16), "red")
        exif = Image.Exif()
        exif[274] = 6
        image.save(path, exif=exif)
        result = self.run_scope(path)
        self.assertEqual(result.returncode, 6, result.stderr)
        with Image.open(self.cache) as preview:
            self.assertEqual(preview.size, (16, 32))

    def test_text_size_command_handles_spaces(self):
        path = self.directory / "text file.txt"
        path.write_text("test preview\n")
        result = self.run_scope(path, "False")
        self.assertIn(result.returncode, (2, 5), result.stderr)
        self.assertNotIn("stat -f", result.stderr)


if __name__ == "__main__":
    unittest.main()
