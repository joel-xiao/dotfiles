"""TokyoNight Moon palette, mapped to ranger's xterm-256 color support."""
from ranger.colorschemes.default import Default
from ranger.gui.color import bold, default, normal


class Scheme(Default):
    progress_bar_color = 61

    def use(self, context):
        fg, bg, attr = super().use(context)
        if context.reset:
            return default, default, normal
        if context.in_browser:
            fg, bg, attr = 252, default, normal
            if context.border:
                fg = 60
            elif context.directory:
                fg, attr = 111, bold
            elif context.link:
                fg = 117 if context.good else 204
            elif context.media:
                fg = 180 if context.image else 141
            elif context.container:
                fg = 216
            elif context.executable:
                fg = 150
            if context.cut or context.copied:
                fg = 103
            if context.marked or context.tag_marker:
                fg, attr = 222, bold
            if context.error or context.badinfo:
                fg = 204
            if context.selected:
                bg, attr = 60, attr | bold
            if context.text and context.highlight:
                fg, bg = 235, 222
            if context.vcsfile and not context.selected:
                if context.vcsconflict:
                    fg = 204
                elif context.vcschanged:
                    fg = 216
                elif context.vcsstaged:
                    fg = 150
                elif context.vcsuntracked:
                    fg = 117
        elif context.in_titlebar:
            fg, bg = 111, default
            if context.hostname:
                fg = 204 if context.bad else 150
            if context.tab and context.good:
                fg, bg = 252, 60
        elif context.in_statusbar:
            fg, bg, attr = 103, default, normal
            if context.bad:
                fg = 204
            elif context.good:
                fg = 117
            if context.marked:
                fg, attr = 222, bold
            if context.loaded:
                bg = self.progress_bar_color
        return fg, bg, attr
