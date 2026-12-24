"""Adapt ranger 1.9.x's Kitty image backend to Ghostty without changing TERM."""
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
)


@register_image_displayer("kitty")
class GhosttyKittyImageDisplayer(KittyImageDisplayer):
    def _late_init(self):
        if os.environ.get("TERM_PROGRAM") != "ghostty":
            return super()._late_init()
        if os.environ.get("TMUX") or os.environ.get("STY"):
            raise ImgDisplayUnsupportedException(
                "Ghostty image previews: run ranger outside tmux/screen"
            )
        try:
            from PIL import Image
        except ImportError as exc:
            raise ImageDisplayError(
                "Install Pillow with the Python interpreter used by ranger"
            ) from exc
        self.backend = Image
        # Direct transmission avoids Ghostty's temporary-file name restrictions,
        # and skips ranger's Kitty-only TERM check and blocking capability probe.
        self.stream = True
        rows, cols, width, height = struct.unpack(
            "HHHH", fcntl.ioctl(sys.stdout, termios.TIOCGWINSZ, b"\0" * 8)
        )
        # Some PTYs omit pixel dimensions. Keep the preview usable in that case.
        self.pix_row = max(1, width // cols) if width and cols else 8
        self.pix_col = max(1, height // rows) if height and rows else 16
        self.needs_late_init = False
