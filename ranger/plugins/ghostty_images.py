"""Adapt ranger 1.9.x's Kitty image backend to Ghostty/WezTerm without changing TERM."""
import base64
import io
import fcntl
import os
import struct
import sys
import termios

from ranger.ext.img_display import (
    ImageDisplayError,
    ImgDisplayUnsupportedException,
    KittyImageDisplayer,
    register_image_displayer,
    temporarily_moved_cursor,
)

# Both set TERM=xterm-256color and speak the Kitty graphics protocol,
# so ranger's stock backend (which requires 'kitty' in TERM) refuses them.
DIRECT_TERMINALS = ("ghostty", "wezterm")


def _direct_transmission():
    return os.environ.get("TERM_PROGRAM", "").lower() in DIRECT_TERMINALS


@register_image_displayer("kitty")
class GhosttyKittyImageDisplayer(KittyImageDisplayer):
    def _late_init(self):
        if not _direct_transmission():
            return super()._late_init()
        if os.environ.get("TMUX") or os.environ.get("STY"):
            raise ImgDisplayUnsupportedException(
                "Kitty image previews: run ranger outside tmux/screen"
            )
        try:
            from PIL import Image
        except ImportError as exc:
            raise ImageDisplayError(
                "Install Pillow with the Python interpreter used by ranger"
            ) from exc
        self.backend = Image
        # Direct transmission avoids temporary-file transfer issues,
        # and skips ranger's Kitty-only TERM check and blocking capability probe.
        self.stream = True
        rows, cols, width, height = struct.unpack(
            "HHHH", fcntl.ioctl(sys.stdout, termios.TIOCGWINSZ, b"\0" * 8)
        )
        # Some PTYs omit pixel dimensions. Keep the preview usable in that case.
        self.pix_row = max(1, width // cols) if width and cols else 8
        self.pix_col = max(1, height // rows) if height and rows else 16
        self.needs_late_init = False

    def draw(self, path, start_x, start_y, width, height):
        if not _direct_transmission():
            return super().draw(path, start_x, start_y, width, height)
        if self.needs_late_init:
            self._late_init()
        if width <= 0 or height <= 0:
            return
        with self.backend.open(path) as original:
            image = original.convert("RGBA")
            image.thumbnail((max(1, width * self.pix_row), max(1, height * self.pix_col)))
            payload = io.BytesIO()
            image.save(payload, format="PNG")
        self.image_id = 1
        # q=2 suppresses replies: curses owns stdin, so never read protocol
        # responses here. C=1 preserves cursor position and avoids scrolling.
        command = {"a": "T", "t": "d", "f": 100, "i": self.image_id, "q": 2, "C": 1}
        with temporarily_moved_cursor(int(start_y), int(start_x)):
            for chunk in self._format_cmd_str(command, base64.b64encode(payload.getvalue())):
                self.stdbout.write(chunk)
            self.stdbout.flush()

    def clear(self, start_x, start_y, width, height):
        if not _direct_transmission():
            return super().clear(start_x, start_y, width, height)
        if self.image_id:
            for chunk in self._format_cmd_str({"a": "d", "d": "I", "i": self.image_id, "q": 2}):
                self.stdbout.write(chunk)
            self.stdbout.flush()
            self.image_id = 0

    def quit(self):
        if not _direct_transmission():
            return super().quit()
        self.clear(0, 0, 0, 0)
