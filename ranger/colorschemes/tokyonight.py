"""Use the shared TokyoNight Moon terminal palette and its exact default background."""
from ranger.colorschemes.default import Default
from ranger.gui.color import bold, default, normal


class Scheme(Default):
    progress_bar_color = 4

    def use(self, context):
        fg, bg, attr = super().use(context)
        if context.reset:
            return default, default, normal
        if context.in_browser:
            fg, bg, attr = 15, default, normal
            if context.border:
                fg = 8
            elif context.directory:
                fg, attr = 4, bold
            elif context.link:
                fg = 6 if context.good else 1
            elif context.media:
                fg = 3 if context.image else 5
            elif context.container:
                fg = 3
            elif context.executable:
                fg = 2
            if context.cut or context.copied:
                fg = 7
            if context.marked or context.tag_marker:
                fg, attr = 3, bold
            if context.error or context.badinfo:
                fg = 1
            if context.selected:
                bg, attr = 8, attr | bold
                if not (context.marked or context.error or context.badinfo):
                    fg = 15
            if context.text and context.highlight:
                fg, bg = 0, 3
            if context.vcsfile and not context.selected:
                if context.vcsconflict:
                    fg = 1
                elif context.vcschanged:
                    fg = 3
                elif context.vcsstaged:
                    fg = 2
                elif context.vcsuntracked:
                    fg = 6
        elif context.in_titlebar:
            fg, bg = 4, default
            if context.hostname:
                fg = 1 if context.bad else 2
            if context.tab and context.good:
                fg, bg = 15, 8
        elif context.in_statusbar:
            fg, bg, attr = 7, default, normal
            if context.bad:
                fg = 1
            elif context.good:
                fg = 6
            if context.marked:
                fg, attr = 3, bold
            if context.loaded:
                bg = self.progress_bar_color
        return fg, bg, attr
