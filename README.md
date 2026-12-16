<div align="center">

# TokyoNight OLED

**A complete terminal setup in [Tokyo Night](https://github.com/folke/tokyonight.nvim) colours, on a true-black background made for OLED screens.**

Prompt · shell · git diffs · btop · Claude Code status line · themes for 6 terminals

[![lint](https://github.com/yungzyx/tokyonight-oled/actions/workflows/lint.yml/badge.svg)](https://github.com/yungzyx/tokyonight-oled/actions/workflows/lint.yml)
![macOS](https://img.shields.io/badge/macOS-supported-7aa2f7?logo=apple&logoColor=white)
![Linux](https://img.shields.io/badge/Linux-supported-9ece6a?logo=linux&logoColor=white)
![zsh](https://img.shields.io/badge/shell-zsh-bb9af7)
[![License: MIT](https://img.shields.io/badge/license-MIT-e0af68)](LICENSE)

<img src="assets/hero.png" alt="Terminal with the TokyoNight OLED prompt: file icons, git status, syntax-highlighted code and a grey autosuggestion" width="820">

</div>

## Why true black?

On an OLED screen a black pixel is switched off. A `#000000` background uses less power, gives
unlimited contrast, and leaves nothing lit behind your text. The usual Tokyo Night background
(`#1a1b26`) keeps every one of those pixels glowing.

This setup keeps the Tokyo Night colours you know and changes three things for OLED:

- **True-black background** everywhere: terminal, prompt, btop and the Claude Code status line.
- **Soft text** (`#c0caf5` rather than white), so letters don't bloom against black at night.
- **No solid colour blocks** sitting in the same place for hours. The prompt and status line
  are plain coloured text, because static bright shapes are what burn in.

## What's inside

| Part | What you get |
|---|---|
| **Prompt** ([Starship](https://starship.rs)) | Folder, git branch and changes, language version, and how long slow commands took. The arrow turns red when a command fails. |
| **zsh** | Autosuggestions, syntax highlighting, menu completion that ignores upper/lowercase, 50k shared history, ↑/↓ prefix search. |
| **Better tools** | `ls` → [eza](https://eza.rocks) with icons and git status · `cat` → [bat](https://github.com/sharkdp/bat) with syntax colours · [fzf](https://github.com/junegunn/fzf) on <kbd>Ctrl</kbd>‑<kbd>R</kbd> / <kbd>Ctrl</kbd>‑<kbd>T</kbd> / <kbd>Alt</kbd>‑<kbd>C</kbd> · [zoxide](https://github.com/ajeetdsouza/zoxide) `z <folder>` |
| **git diffs** ([delta](https://github.com/dandavison/delta)) | Line numbers, syntax colours, and dim red/green backgrounds that suit black. |
| **btop** | A matching theme for the system monitor. |
| **Claude Code status line** | Live context, 5‑hour and 7‑day usage bars that fit any pane width. [More below](#claude-code-status-line). |
| **Terminal themes** | Ghostty, Rex, kitty, Alacritty, WezTerm and iTerm2. |

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/yungzyx/tokyonight-oled/main/install.sh | bash
```

Or clone it first and look around:

```sh
git clone https://github.com/yungzyx/tokyonight-oled.git
cd tokyonight-oled
./install.sh --dry-run   # show what would change
./install.sh             # asks before each part
```

The installer asks before each step and **backs up every file it replaces** (as
`<file>.tokyonight-oled.bak`). It adds one line to your `~/.zshrc` and leaves the rest of that
file alone. Running it again is safe.

<details>
<summary><b>Installer options</b></summary>

```text
-y, --yes            Install without asking
-n, --dry-run        Show what would happen, change nothing
    --only LIST      Only these parts (comma separated)
    --skip LIST      Skip these parts (comma separated)
    --style STYLE    Prompt style: slim (default, OLED friendly) or blocks
```

Parts: `deps` `fonts` `zsh` `starship` `git` `btop` `claude` `terminal`

```sh
./install.sh --only starship,btop          # just the prompt and btop theme
./install.sh --yes --skip deps,fonts       # everything except Homebrew installs
curl -fsSL https://raw.githubusercontent.com/yungzyx/tokyonight-oled/main/install.sh | bash -s -- --yes
```

</details>

**Requirements:** zsh, and a terminal with 24‑bit colour. On macOS the installer can get
everything else through [Homebrew](https://brew.sh): starship, eza, bat, fzf, zoxide,
zsh‑autosuggestions, zsh‑syntax‑highlighting, git‑delta, jq, btop and the
[JetBrainsMono Nerd Font](https://www.nerdfonts.com). On Linux without Homebrew, install
those with your package manager; the installer tells you what's missing.

After installing, **set your terminal's font to "JetBrainsMono Nerd Font"** so the icons show.

## Claude Code status line

A two-line status bar for [Claude Code](https://code.claude.com) that refreshes as you work:

<img src="assets/statusline.png" alt="Claude Code status line in three states: plenty of room, close to limits with warnings, and a narrow pane" width="820">

| | |
|---|---|
| **Line 1** | Model and effort · folder, branch and git changes · session time and lines changed · prompt-cache timer |
| **ctx** | How full the context is. The limit shown is where Claude Code starts compacting, not the model's full window, so the percentage matches Claude Code's own. |
| **5h / 7d** | Your 5-hour and 7-day usage limits, with time until each resets. |
| **Colours** | Green, then yellow from 60%, then red from 85%. Near a limit the label changes to **⚠ compact soon** or **⚠ resets 39m**. |
| **cache** | How long the conversation stays cached if you step away. Yellow under 5 minutes. |
| **Any width** | It picks the fullest layout that fits the pane: the bars get shorter first, then less important details drop out. Nothing gets cut off mid-line. |

It runs in about 25 ms per refresh and uses only `jq` and `git`. The cost estimate only appears
on pay-as-you-go API billing; with a subscription, the usage bars are what count.

Try it without Claude: `./tools/statusline-demo.sh`

## Screenshots

<table>
<tr>
<td width="50%"><img src="assets/diff.png" alt="git diff shown through delta with line numbers and dim red and green backgrounds"></td>
<td width="50%"><img src="assets/btop.png" alt="btop CPU panel in Tokyo Night colours on black"></td>
</tr>
<tr>
<td align="center"><code>git diff</code> through delta</td>
<td align="center">btop</td>
</tr>
</table>

## Palette

<img src="assets/palette.png" alt="The 16 terminal colours and UI colours with their hex codes" width="560">

Print it in your terminal with `./tools/palette.sh`.

## Terminal themes

The installer detects your terminal and installs the matching theme. To set one up by hand,
the files are in [`themes/`](themes):

| Terminal | File | How to use it |
|---|---|---|
| [Ghostty](https://ghostty.org) | `themes/ghostty/TokyoNight OLED` | Copy to `~/.config/ghostty/themes/`, then add `theme = TokyoNight OLED` to your config |
| Rex | `themes/ghostty/TokyoNight OLED` | Command palette → **Import Theme File** |
| [kitty](https://sw.kovidgoyal.net/kitty/) | `themes/kitty/tokyonight-oled.conf` | Copy to `~/.config/kitty/themes/`, then add `include themes/tokyonight-oled.conf` to `kitty.conf` |
| [Alacritty](https://alacritty.org) | `themes/alacritty/tokyonight-oled.toml` | Add it to `import` under `[general]` in `alacritty.toml` |
| [WezTerm](https://wezterm.org) | `themes/wezterm/tokyonight-oled.toml` | Copy to `~/.config/wezterm/colors/`, then set `config.color_scheme = "TokyoNight OLED"` |
| [iTerm2](https://iterm2.com) | `themes/iterm2/TokyoNight OLED.itermcolors` | Double-click it, then choose it under Settings → Profiles → Colors → Color Presets |

macOS Terminal.app can't show 24-bit colour, so use one of the terminals above.

All the themes are generated from one palette in [`tools/gen_themes.py`](tools/gen_themes.py).
Change a colour there and run `python3 tools/gen_themes.py`.

## Customize

| Want to… | Do this |
|---|---|
| Keep your own `ls`/`cat` | Put `export TOKYONIGHT_OLED_NO_ALIASES=1` **above** the tokyonight-oled lines in `~/.zshrc` |
| Keep your own history/completion setup (e.g. oh-my-zsh) | `export TOKYONIGHT_OLED_NO_OPTIONS=1`, also above those lines |
| Use the vivid prompt with filled segments | `./install.sh --only starship --style blocks` |
| Change the prompt | Edit `~/.config/starship.toml` ([Starship docs](https://starship.rs/config/)) |
| Change the status line | Edit `~/.claude/statusline-tokyonight-oled.sh` |

## Uninstall

```sh
~/.local/share/tokyonight-oled/uninstall.sh
```

This puts back every file the installer replaced, removes the files it added, takes its line
out of `~/.zshrc` (keeping anything you added since), and restores your previous Claude Code
status line. Homebrew packages and the font stay installed. Themes you imported into Rex or
iTerm2 stay in their theme lists.

## More OLED tips (macOS)

- **System Settings → Control Center:** auto-hide the menu bar, and the Dock in Desktop & Dock,
  so they aren't lit all day.
- **Lock Screen:** turn the display off after a few minutes idle.
- **Displays:** keep automatic brightness on, and avoid hours of static content at full brightness.

## Troubleshooting

<details>
<summary><b>Icons show as boxes or question marks</b></summary>

Your terminal isn't using a Nerd Font. Install JetBrainsMono Nerd Font (`./install.sh --only fonts`)
and select **JetBrainsMono Nerd Font** in your terminal's font settings.
</details>

<details>
<summary><b>The status line doesn't appear in Claude Code</b></summary>

Check that `jq` is installed and that `~/.claude/settings.json` has a `statusLine` entry pointing
to `statusline-tokyonight-oled.sh`. Recent Claude Code versions only run status line commands in
folders you've trusted.
</details>

<details>
<summary><b>It conflicts with oh-my-zsh, prezto, etc.</b></summary>

Set `TOKYONIGHT_OLED_NO_OPTIONS=1` (and `TOKYONIGHT_OLED_NO_ALIASES=1` if you like) above the
tokyonight-oled lines in `~/.zshrc`. You still get the prompt, colours, plugins and tools.
</details>

## Credits

- Colours: [Tokyo Night](https://github.com/enkia/tokyo-night-vscode-theme) by enkia, via
  [folke/tokyonight.nvim](https://github.com/folke/tokyonight.nvim) (MIT).
- Built on [Starship](https://starship.rs), [eza](https://eza.rocks), [bat](https://github.com/sharkdp/bat),
  [fzf](https://github.com/junegunn/fzf), [zoxide](https://github.com/ajeetdsouza/zoxide),
  [delta](https://github.com/dandavison/delta), [btop](https://github.com/aristocratos/btop),
  [zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions) and
  [zsh-syntax-highlighting](https://github.com/zsh-users/zsh-syntax-highlighting).

## License

[MIT](LICENSE)
