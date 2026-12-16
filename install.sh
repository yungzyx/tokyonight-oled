#!/usr/bin/env bash
# tokyonight-oled installer — https://github.com/yungzyx/tokyonight-oled
#
#   ./install.sh                 interactive: asks before each part
#   ./install.sh --yes           install everything without asking
#   ./install.sh --only zsh,starship
#   ./install.sh --skip deps,fonts --dry-run
#
# Every file it replaces is backed up first (as <file>.tokyonight-oled.bak)
# and ./uninstall.sh puts it back. Safe to run again.

set -euo pipefail

REPO="yungzyx/tokyonight-oled"
REPO_URL="https://github.com/${REPO}.git"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/tokyonight-oled"
STATE="$DEST/state"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
ZSHRC="${ZDOTDIR:-$HOME}/.zshrc"
MARK_BEGIN="# >>> tokyonight-oled >>>"
MARK_END="# <<< tokyonight-oled <<<"

ALL_PARTS="deps fonts zsh starship git btop claude terminal"
BREW_PKGS="starship eza bat fzf zoxide zsh-autosuggestions zsh-syntax-highlighting git-delta jq btop"

YES=0 DRY=0 ONLY="" SKIP="" STYLE="slim"

# ── output ──────────────────────────────────────────────────────────
if [ -t 1 ]; then
  c_blue=$'\033[38;2;122;162;247m' c_green=$'\033[38;2;158;206;106m'
  c_yellow=$'\033[38;2;224;175;104m' c_red=$'\033[38;2;247;118;142m'
  c_muted=$'\033[38;2;86;95;137m' c_bold=$'\033[1m' c_off=$'\033[0m'
else
  c_blue="" c_green="" c_yellow="" c_red="" c_muted="" c_bold="" c_off=""
fi
step() { printf '\n%s%s==>%s %s%s%s\n' "$c_bold" "$c_blue" "$c_off" "$c_bold" "$*" "$c_off"; }
ok()   { printf '  %s✓%s %s\n' "$c_green" "$c_off" "$*"; }
info() { printf '  %s%s%s\n' "$c_muted" "$*" "$c_off"; }
warn() { printf '  %s!%s %s\n' "$c_yellow" "$c_off" "$*"; }
die()  { printf '%serror:%s %s\n' "$c_red" "$c_off" "$*" >&2; exit 1; }

usage() {
  cat <<EOF
Usage: install.sh [options]

Options:
  -y, --yes            Install without asking
  -n, --dry-run        Show what would happen, change nothing
      --only LIST      Only these parts (comma separated)
      --skip LIST      Skip these parts (comma separated)
      --style STYLE    Prompt style: slim (default, OLED friendly) or blocks
  -h, --help           Show this help

Parts:
  deps      Homebrew packages: ${BREW_PKGS}
  fonts     JetBrainsMono Nerd Font (macOS, via Homebrew)
  zsh       Shell setup, sourced from ~/.zshrc
  starship  Prompt theme (~/.config/starship.toml)
  git       delta pager for diffs (global git include)
  btop      btop colour theme
  claude    Claude Code status line (context + usage bars)
  terminal  Colour theme for your terminal app
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    -y|--yes) YES=1 ;;
    -n|--dry-run) DRY=1 ;;
    --only) ONLY="${2:?--only needs a list}"; shift ;;
    --only=*) ONLY="${1#*=}" ;;
    --skip) SKIP="${2:?--skip needs a list}"; shift ;;
    --skip=*) SKIP="${1#*=}" ;;
    --style) STYLE="${2:?--style needs a value}"; shift ;;
    --style=*) STYLE="${1#*=}" ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; die "unknown option: $1" ;;
  esac
  shift
done
case "$STYLE" in slim|blocks) ;; *) die "--style must be slim or blocks" ;; esac
for p in $(printf '%s' "$ONLY,$SKIP" | tr ',' ' '); do
  case " $ALL_PARTS " in *" $p "*) ;; *) die "unknown part: $p (choose from: $ALL_PARTS)" ;; esac
done

# ── helpers ─────────────────────────────────────────────────────────
has() { command -v "$1" >/dev/null 2>&1; }

run() {  # run a command, or print it in dry-run mode
  if [ "$DRY" = 1 ]; then printf '  %s$ %s%s\n' "$c_muted" "$*" "$c_off"; else "$@"; fi
}

wanted() {  # is this part selected?
  local p="$1"
  if [ -n "$ONLY" ]; then case ",$ONLY," in *",$p,"*) ;; *) return 1 ;; esac; fi
  case ",$SKIP," in *",$p,"*) return 1 ;; esac
  return 0
}

TTY=""
if [ -r /dev/tty ] && (exec </dev/tty) 2>/dev/null; then TTY=/dev/tty; fi
confirm() {  # confirm "question" -> 0 for yes
  [ "$YES" = 1 ] && return 0
  [ -z "$TTY" ] && die "no terminal to ask questions on; re-run with --yes"
  local a
  printf '  %s?%s %s %s[Y/n]%s ' "$c_blue" "$c_off" "$1" "$c_muted" "$c_off"
  read -r a <"$TTY" || a=""
  case "$a" in [nN]*) return 1 ;; *) return 0 ;; esac
}

backup() {  # keep the user's original once; later runs never overwrite it
  local f="$1"
  [ -e "$f" ] || return 0
  if [ -e "$f.tokyonight-oled.bak" ]; then
    info "backup already exists: $f.tokyonight-oled.bak"
  else
    run cp -p "$f" "$f.tokyonight-oled.bak"
    ok "backed up $f"
  fi
  record backups "$f"
}

record() {  # record LIST PATH  — remembered for uninstall.sh
  [ "$DRY" = 1 ] && return 0
  mkdir -p "$STATE"
  grep -qxF "$2" "$STATE/$1" 2>/dev/null || echo "$2" >>"$STATE/$1"
}

install_file() {  # install_file SRC DST  (backs up DST if it differs)
  local src="$1" dst="$2"
  if [ -e "$dst" ] && cmp -s "$src" "$dst"; then ok "up to date: $dst"; return 0; fi
  backup "$dst"
  run mkdir -p "$(dirname "$dst")"
  run cp "$src" "$dst"
  record installed "$dst"
  ok "installed $dst"
}

# ── locate the project files (works from a clone or piped from curl) ──
SELF_DIR=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
  SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi
if [ -n "$SELF_DIR" ] && [ -f "$SELF_DIR/zsh/tokyonight-oled.zsh" ]; then
  SRC="$SELF_DIR"
else
  has git || die "git is required to download tokyonight-oled"
  SRC="$(mktemp -d)"
  trap 'rm -rf "$SRC"' EXIT
  step "Downloading tokyonight-oled"
  git clone --quiet --depth 1 "$REPO_URL" "$SRC" || die "could not clone $REPO_URL"
  ok "downloaded"
fi

OS="$(uname -s)"
printf '%s%s  tokyonight-oled%s %s— Tokyo Night, tuned for OLED%s\n' "$c_bold" "$c_blue" "$c_off" "$c_muted" "$c_off"
[ "$DRY" = 1 ] && warn "dry run: nothing will be changed"

# Copy the project to a stable location so ~/.zshrc can source it.
if [ "$SRC" != "$DEST" ]; then
  run mkdir -p "$DEST"
  for d in zsh starship btop claude git themes; do
    run rm -rf "${DEST:?}/$d"
    run cp -R "$SRC/$d" "$DEST/$d"
  done
  run cp "$SRC/uninstall.sh" "$DEST/uninstall.sh"
fi

# ── deps ────────────────────────────────────────────────────────────
if wanted deps; then
  step "Command-line tools"
  if has brew; then
    missing=""
    for p in $BREW_PKGS; do brew list --formula "$p" >/dev/null 2>&1 || missing="$missing $p"; done
    if [ -z "$missing" ]; then
      ok "all installed"
    elif confirm "Install with Homebrew:${missing}?"; then
      # shellcheck disable=SC2086
      run brew install $missing
      ok "installed${missing}"
    else
      info "skipped"
    fi
  else
    warn "Homebrew not found. Install these with your package manager:"
    info "$BREW_PKGS"
    [ "$OS" = Linux ] && info "e.g. sudo apt install zsh-autosuggestions zsh-syntax-highlighting fzf bat jq btop, plus https://starship.rs and https://eza.rocks"
  fi
fi

# ── fonts ───────────────────────────────────────────────────────────
if wanted fonts; then
  step "Nerd Font"
  if [ "$OS" = Darwin ] && has brew; then
    if brew list --cask font-jetbrains-mono-nerd-font >/dev/null 2>&1; then
      ok "JetBrainsMono Nerd Font already installed"
    elif confirm "Install JetBrainsMono Nerd Font?"; then
      run brew install --cask font-jetbrains-mono-nerd-font
      ok "installed"
    fi
    info "Select \"JetBrainsMono Nerd Font\" in your terminal's font settings."
  else
    info "Download JetBrainsMono Nerd Font from https://www.nerdfonts.com/font-downloads"
  fi
fi

# ── zsh ─────────────────────────────────────────────────────────────
if wanted zsh; then
  step "zsh setup"
  if grep -qF "$MARK_BEGIN" "$ZSHRC" 2>/dev/null; then
    ok "already sourced from $ZSHRC"
  elif confirm "Add tokyonight-oled to $ZSHRC?"; then
    backup "$ZSHRC"
    if [ "$DRY" = 1 ]; then
      run "append source line to $ZSHRC"
    else
      {
        printf '\n%s\n' "$MARK_BEGIN"
        printf '[ -r "%s/zsh/tokyonight-oled.zsh" ] && source "%s/zsh/tokyonight-oled.zsh"\n' "$DEST" "$DEST"
        printf '%s\n' "$MARK_END"
      } >>"$ZSHRC"
    fi
    ok "added to $ZSHRC"
  fi
fi

# ── starship ────────────────────────────────────────────────────────
if wanted starship; then
  step "Starship prompt ($STYLE)"
  src="$SRC/starship/starship.toml"; [ "$STYLE" = blocks ] && src="$SRC/starship/starship-blocks.toml"
  target="${STARSHIP_CONFIG:-$CONFIG_HOME/starship.toml}"
  if confirm "Install the $STYLE prompt to $target?"; then
    install_file "$src" "$target"
    has starship || warn "starship isn't installed yet (part: deps)"
  fi
fi

# ── git ─────────────────────────────────────────────────────────────
if wanted git; then
  step "git diffs (delta)"
  inc="$DEST/git/delta.gitconfig"
  if grep -qxF "$inc" < <(git config --global --get-all include.path 2>/dev/null); then
    ok "already included in your global git config"
  elif confirm "Use delta for git diffs (adds an include to ~/.gitconfig)?"; then
    run git config --global --add include.path "$inc"
    ok "added include.path $inc"
    has delta || warn "delta isn't installed yet (part: deps)"
  fi
fi

# ── btop ────────────────────────────────────────────────────────────
if wanted btop; then
  step "btop theme"
  bdir="$CONFIG_HOME/btop"
  if confirm "Install the btop theme?"; then
    install_file "$SRC/btop/tokyo-night-oled.theme" "$bdir/themes/tokyo-night-oled.theme"
    conf="$bdir/btop.conf" theme_path="$bdir/themes/tokyo-night-oled.theme"
    if [ "$DRY" = 1 ]; then
      run "set color_theme in $conf"
    elif [ -f "$conf" ]; then
      backup "$conf"
      tmp="$(mktemp)"
      grep -v -E '^(color_theme|theme_background|truecolor) *=' "$conf" >"$tmp" || true
      printf 'color_theme = "%s"\ntheme_background = true\ntruecolor = true\n' "$theme_path" >>"$tmp"
      mv "$tmp" "$conf"
      ok "set color_theme in $conf"
    else
      mkdir -p "$bdir"
      printf 'color_theme = "%s"\ntheme_background = true\ntruecolor = true\nrounded_corners = true\n' "$theme_path" >"$conf"
      record created "$conf"
      ok "created $conf"
    fi
  fi
fi

# ── claude ──────────────────────────────────────────────────────────
if wanted claude; then
  step "Claude Code status line"
  if [ ! -d "$CLAUDE_DIR" ] && ! has claude; then
    info "Claude Code not found, skipping"
  elif ! has jq; then
    warn "jq is required for the status line (part: deps)"
  elif confirm "Set the Claude Code status line (context + usage bars)?"; then
    script="$CLAUDE_DIR/statusline-tokyonight-oled.sh"
    install_file "$SRC/claude/statusline.sh" "$script"
    run chmod +x "$script"
    settings="$CLAUDE_DIR/settings.json"
    if [ "$DRY" = 1 ]; then
      run "set statusLine in $settings"
    else
      mkdir -p "$STATE"
      [ -f "$settings" ] || echo '{}' >"$settings"
      jq -e . "$settings" >/dev/null || die "$settings is not valid JSON; fix it and re-run"
      # remember the previous status line once, so uninstall can restore it
      [ -f "$STATE/claude-statusline.prev.json" ] || jq '.statusLine // null' "$settings" >"$STATE/claude-statusline.prev.json"
      tmp="$(mktemp)"
      jq --arg cmd "$script" '.statusLine = {type: "command", command: $cmd, padding: 1, refreshInterval: 30}' "$settings" >"$tmp"
      jq -e . "$tmp" >/dev/null && mv "$tmp" "$settings"
      ok "statusLine set in $settings"
    fi
  fi
fi

# ── terminal ────────────────────────────────────────────────────────
if wanted terminal; then
  step "Terminal colour theme"
  T="${SRC}/themes"
  term="unknown"
  case "${TERM_PROGRAM:-}" in
    ghostty) term=ghostty ;; rex) term=rex ;; iTerm.app) term=iterm2 ;;
    WezTerm) term=wezterm ;; Apple_Terminal) term=apple ;;
  esac
  [ -n "${KITTY_WINDOW_ID:-}" ] && term=kitty
  [ -n "${ALACRITTY_SOCKET:-}${ALACRITTY_WINDOW_ID:-}" ] && term=alacritty
  case "$term" in
    ghostty)
      if confirm "Install the Ghostty theme?"; then
        install_file "$T/ghostty/TokyoNight OLED" "$CONFIG_HOME/ghostty/themes/TokyoNight OLED"
        info "Add to your Ghostty config:  theme = TokyoNight OLED"
      fi ;;
    rex)
      if confirm "Import the theme into Rex?"; then
        install_file "$T/ghostty/TokyoNight OLED" "$CONFIG_HOME/rex/themes/TokyoNight OLED"
        if [ "$DRY" = 0 ] && rex "do" client.theme.import path="$CONFIG_HOME/rex/themes/TokyoNight OLED" >/dev/null 2>&1; then
          ok "imported and selected in Rex"
        else
          info "In Rex: Command Palette → Import Theme File → $CONFIG_HOME/rex/themes/TokyoNight OLED"
        fi
      fi ;;
    kitty)
      if confirm "Install the kitty theme?"; then
        install_file "$T/kitty/tokyonight-oled.conf" "$CONFIG_HOME/kitty/themes/tokyonight-oled.conf"
        info "Add to kitty.conf:  include themes/tokyonight-oled.conf"
      fi ;;
    alacritty)
      if confirm "Install the Alacritty theme?"; then
        install_file "$T/alacritty/tokyonight-oled.toml" "$CONFIG_HOME/alacritty/themes/tokyonight-oled.toml"
        info "Add to alacritty.toml:  [general] import = [\"~/.config/alacritty/themes/tokyonight-oled.toml\"]"
      fi ;;
    wezterm)
      if confirm "Install the WezTerm colour scheme?"; then
        install_file "$T/wezterm/tokyonight-oled.toml" "$CONFIG_HOME/wezterm/colors/tokyonight-oled.toml"
        info "Add to wezterm.lua:  config.color_scheme = \"TokyoNight OLED\""
      fi ;;
    iterm2)
      if confirm "Import the iTerm2 colour preset?"; then
        run open "$T/iterm2/TokyoNight OLED.itermcolors"
        info "Then: Settings → Profiles → Colors → Color Presets → TokyoNight OLED"
      fi ;;
    apple)
      warn "Terminal.app can't show 24-bit colour, so the theme won't look right."
      info "Try Ghostty (https://ghostty.org), Rex, iTerm2, kitty or WezTerm." ;;
    *)
      info "Couldn't detect your terminal. Theme files for Ghostty, Rex, kitty,"
      info "Alacritty, WezTerm and iTerm2 are in: $DEST/themes" ;;
  esac
fi

step "Done"
if [ "$DRY" = 1 ]; then
  info "Dry run finished; nothing was changed."
else
  ok "Open a new terminal tab (or run: exec zsh) to see it."
  info "To undo everything: $DEST/uninstall.sh"
fi
