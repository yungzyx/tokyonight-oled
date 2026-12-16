#!/usr/bin/env bash
# tokyonight-oled uninstaller — https://github.com/yungzyx/tokyonight-oled
#
# Puts back every file the installer replaced, removes the files it added,
# and restores your previous Claude Code status line. Homebrew packages and
# fonts are left installed (other things may use them).
#
#   ./uninstall.sh          asks once, then undoes everything
#   ./uninstall.sh --yes    no questions

set -euo pipefail

DEST="${XDG_DATA_HOME:-$HOME/.local/share}/tokyonight-oled"
STATE="$DEST/state"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
ZSHRC="${ZDOTDIR:-$HOME}/.zshrc"
MARK_BEGIN="# >>> tokyonight-oled >>>"
MARK_END="# <<< tokyonight-oled <<<"
YES=0

case "${1:-}" in
  -y|--yes) YES=1 ;;
  -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  "") ;;
  *) echo "unknown option: $1" >&2; exit 1 ;;
esac

if [ -t 1 ]; then
  c_green=$'\033[38;2;158;206;106m' c_muted=$'\033[38;2;86;95;137m'
  c_blue=$'\033[38;2;122;162;247m' c_bold=$'\033[1m' c_off=$'\033[0m'
else
  c_green="" c_muted="" c_blue="" c_bold="" c_off=""
fi
ok()   { printf '  %s✓%s %s\n' "$c_green" "$c_off" "$*"; }
info() { printf '  %s%s%s\n' "$c_muted" "$*" "$c_off"; }

lines() { [ -f "$STATE/$1" ] && cat "$STATE/$1" || true; }

if [ "$YES" != 1 ]; then
  printf '%s%sRemove tokyonight-oled and restore your previous setup?%s [y/N] ' "$c_bold" "$c_blue" "$c_off"
  read -r a </dev/tty || a=""
  case "$a" in [yY]*) ;; *) echo "Cancelled."; exit 0 ;; esac
fi

# 1. ~/.zshrc: remove only our block (anything you added since is kept)
if grep -qF "$MARK_BEGIN" "$ZSHRC" 2>/dev/null; then
  tmp="$(mktemp)"
  # drop our block plus the one blank line the installer put before it
  awk -v b="$MARK_BEGIN" -v e="$MARK_END" '
    function flush() { while (blank > 0) { print ""; blank-- } }
    $0 == b { if (blank > 0) blank--; flush(); skip = 1; next }
    $0 == e { skip = 0; next }
    skip    { next }
    $0 == "" { blank++; next }
    { flush(); print }
    END { flush() }' "$ZSHRC" >"$tmp"
  cat "$tmp" >"$ZSHRC" && rm -f "$tmp"
  rm -f "$ZSHRC.tokyonight-oled.bak"
  ok "removed from $ZSHRC"
fi

# 2. installed files: restore the original if there was one, else delete
while IFS= read -r f; do
  [ -n "$f" ] || continue
  if [ -e "$f.tokyonight-oled.bak" ]; then
    mv -f "$f.tokyonight-oled.bak" "$f"; ok "restored $f"
  elif [ -e "$f" ]; then
    rm -f "$f"; ok "removed $f"
  fi
done < <(lines installed)

# 3. other files that were edited in place (e.g. btop.conf)
while IFS= read -r f; do
  [ -n "$f" ] && [ "$f" != "$ZSHRC" ] && [ -e "$f.tokyonight-oled.bak" ] || continue
  mv -f "$f.tokyonight-oled.bak" "$f"; ok "restored $f"
done < <(lines backups)

# 4. files the installer created from scratch
while IFS= read -r f; do
  [ -n "$f" ] && [ -e "$f" ] || continue
  rm -f "$f"; ok "removed $f"
done < <(lines created)

# 5. git include
inc="$DEST/git/delta.gitconfig"
if grep -qxF "$inc" < <(git config --global --get-all include.path 2>/dev/null); then
  git config --global --fixed-value --unset-all include.path "$inc" 2>/dev/null \
    || git config --global --unset-all include.path "^$(printf '%s' "$inc" | sed 's/[.[\*^$/]/\\&/g')\$"
  ok "removed delta include from global git config"
fi

# 6. Claude Code status line: put the previous one back
settings="$CLAUDE_DIR/settings.json"
if [ -f "$settings" ] && command -v jq >/dev/null 2>&1 \
   && jq -e '.statusLine.command // "" | test("statusline-tokyonight-oled")' "$settings" >/dev/null 2>&1; then
  prev="null"; [ -f "$STATE/claude-statusline.prev.json" ] && prev="$(cat "$STATE/claude-statusline.prev.json")"
  tmp="$(mktemp)"
  jq --argjson prev "$prev" 'if $prev == null then del(.statusLine) else .statusLine = $prev end' "$settings" >"$tmp" \
    && jq -e . "$tmp" >/dev/null && mv "$tmp" "$settings"
  ok "restored previous Claude Code status line"
fi

# 7. the project files themselves
rm -rf "$DEST"
ok "removed $DEST"

echo
info "Done. Open a new terminal tab to see your old setup."
info "Homebrew packages and the Nerd Font were left installed."
info "Themes imported into Rex or iTerm2 stay in their theme lists; switch back there."
