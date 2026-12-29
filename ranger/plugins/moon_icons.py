"""Small Nerd Font file icons; no subprocesses or extra dependencies."""
from ranger.api import register_linemode
from ranger.core.linemode import LinemodeBase


@register_linemode
class MoonIcons(LinemodeBase):
    name = "moon_icons"
    icons = {
        "py": "", "lua": "", "js": "", "jsx": "", "ts": "", "tsx": "",
        "vue": "", "rs": "", "go": "", "c": "", "h": "", "cpp": "",
        "html": "", "css": "", "scss": "", "json": "", "toml": "",
        "yaml": "", "yml": "", "md": "", "txt": "", "pdf": "",
        "sh": "", "bash": "", "zsh": "", "zip": "", "gz": "",
        "tar": "", "7z": "", "png": "", "jpg": "", "jpeg": "",
        "webp": "", "svg": "", "gif": "", "mp4": "", "mov": "",
        "mp3": "", "flac": "", "wav": "",
    }

    def filetitle(self, fobj, metadata):
        if fobj.is_link:
            icon = ""
        elif fobj.is_directory:
            icon = ""
        else:
            icon = self.icons.get((fobj.extension or "").lower(), "")
        return "%s  %s" % (icon, fobj.relative_path)
