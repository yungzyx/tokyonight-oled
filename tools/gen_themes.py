#!/usr/bin/env python3
"""Generate every terminal theme in themes/ from one palette.

Run from the repo root:  python3 tools/gen_themes.py
"""
from pathlib import Path

NAME = "TokyoNight OLED"
SLUG = "tokyonight-oled"

# Tokyo Night palette (enkia / folke) with a true-black background for OLED.
P = {
    "background": "#000000",
    "foreground": "#c0caf5",
    "cursor": "#c0caf5",
    "cursor_text": "#000000",
    "selection_bg": "#283457",
    "selection_fg": "#c0caf5",
    "ansi": [  # 0-7
        "#15161e", "#f7768e", "#9ece6a", "#e0af68",
        "#7aa2f7", "#bb9af7", "#7dcfff", "#a9b1d6",
    ],
    "bright": [  # 8-15
        "#414868", "#f7768e", "#9ece6a", "#e0af68",
        "#7aa2f7", "#bb9af7", "#7dcfff", "#c0caf5",
    ],
}
NAMES = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"]
HEADER = f"{NAME} — Tokyo Night with a true-black background for OLED displays"

ROOT = Path(__file__).resolve().parent.parent / "themes"


def write(rel: str, text: str) -> None:
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    print(f"wrote themes/{rel}")


def ghostty() -> str:
    lines = [f"# {HEADER}"]
    for i, c in enumerate(P["ansi"] + P["bright"]):
        lines.append(f"palette = {i}={c}")
    lines += [
        f"background = {P['background']}",
        f"foreground = {P['foreground']}",
        f"cursor-color = {P['cursor']}",
        f"cursor-text = {P['cursor_text']}",
        f"selection-background = {P['selection_bg']}",
        f"selection-foreground = {P['selection_fg']}",
    ]
    return "\n".join(lines) + "\n"


def kitty() -> str:
    lines = [f"# {HEADER}", ""]
    lines += [
        f"background {P['background']}",
        f"foreground {P['foreground']}",
        f"cursor {P['cursor']}",
        f"cursor_text_color {P['cursor_text']}",
        f"selection_background {P['selection_bg']}",
        f"selection_foreground {P['selection_fg']}",
        "",
    ]
    for i, c in enumerate(P["ansi"] + P["bright"]):
        lines.append(f"color{i} {c}")
    return "\n".join(lines) + "\n"


def alacritty() -> str:
    def block(title: str, colors: list) -> list:
        out = [f"[colors.{title}]"]
        out += [f'{n} = "{c}"' for n, c in zip(NAMES, colors)]
        return out + [""]

    lines = [f"# {HEADER}", "", "[colors.primary]",
             f'background = "{P["background"]}"',
             f'foreground = "{P["foreground"]}"', "",
             "[colors.cursor]",
             f'cursor = "{P["cursor"]}"',
             f'text = "{P["cursor_text"]}"', "",
             "[colors.selection]",
             f'background = "{P["selection_bg"]}"',
             f'text = "{P["selection_fg"]}"', ""]
    lines += block("normal", P["ansi"]) + block("bright", P["bright"])
    return "\n".join(lines)


def wezterm() -> str:
    q = lambda cs: ", ".join(f'"{c}"' for c in cs)  # noqa: E731
    return "\n".join([
        f"# {HEADER}",
        "[colors]",
        f'background = "{P["background"]}"',
        f'foreground = "{P["foreground"]}"',
        f'cursor_bg = "{P["cursor"]}"',
        f'cursor_border = "{P["cursor"]}"',
        f'cursor_fg = "{P["cursor_text"]}"',
        f'selection_bg = "{P["selection_bg"]}"',
        f'selection_fg = "{P["selection_fg"]}"',
        f"ansi = [{q(P['ansi'])}]",
        f"brights = [{q(P['bright'])}]",
        "",
        "[metadata]",
        f'name = "{NAME}"',
        'origin_url = "https://github.com/folke/tokyonight.nvim"',
        "",
    ])


def iterm2() -> str:
    def entry(key: str, hexc: str) -> str:
        r, g, b = (int(hexc[i:i + 2], 16) / 255 for i in (1, 3, 5))
        return (f"\t<key>{key}</key>\n\t<dict>\n"
                f"\t\t<key>Alpha Component</key>\n\t\t<real>1</real>\n"
                f"\t\t<key>Blue Component</key>\n\t\t<real>{b:.6f}</real>\n"
                f"\t\t<key>Color Space</key>\n\t\t<string>sRGB</string>\n"
                f"\t\t<key>Green Component</key>\n\t\t<real>{g:.6f}</real>\n"
                f"\t\t<key>Red Component</key>\n\t\t<real>{r:.6f}</real>\n"
                f"\t</dict>\n")

    body = "".join(entry(f"Ansi {i} Color", c)
                   for i, c in enumerate(P["ansi"] + P["bright"]))
    body += entry("Background Color", P["background"])
    body += entry("Foreground Color", P["foreground"])
    body += entry("Bold Color", P["foreground"])
    body += entry("Cursor Color", P["cursor"])
    body += entry("Cursor Text Color", P["cursor_text"])
    body += entry("Selection Color", P["selection_bg"])
    body += entry("Selected Text Color", P["selection_fg"])
    return ('<?xml version="1.0" encoding="UTF-8"?>\n'
            '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" '
            '"http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
            '<plist version="1.0">\n<dict>\n' + body + "</dict>\n</plist>\n")


if __name__ == "__main__":
    write("ghostty/TokyoNight OLED", ghostty())   # Ghostty and Rex
    write(f"kitty/{SLUG}.conf", kitty())
    write(f"alacritty/{SLUG}.toml", alacritty())
    write(f"wezterm/{SLUG}.toml", wezterm())
    write("iterm2/TokyoNight OLED.itermcolors", iterm2())
