#!/usr/bin/env bash
# End-to-end test: install into a throwaway HOME, check the result, uninstall,
# and check that every original file is back byte-for-byte.
#   tests/install_cycle.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
pass=0
ok()   { pass=$((pass + 1)); printf '  ok  %s\n' "$*"; }
fail() { printf '  FAIL %s\n' "$*" >&2; exit 1; }

# A home with existing configs that must survive.
mkdir -p "$T/.config/btop" "$T/.claude" "$T/orig"
printf '# my zshrc\n\nexport FOO=1\n' >"$T/.zshrc"
# shellcheck disable=SC2016  # a literal starship format string
printf 'format = "$all"\n' >"$T/.config/starship.toml"
printf 'color_theme = "Default"\nupdate_ms = 1500\n' >"$T/.config/btop/btop.conf"
printf '{"model":"opus","statusLine":{"type":"command","command":"echo old"}}\n' >"$T/.claude/settings.json"
printf '[user]\n\tname = Test\n' >"$T/.gitconfig"
for f in .zshrc .config/starship.toml .config/btop/btop.conf .claude/settings.json .gitconfig; do
  cp "$T/$f" "$T/orig/$(basename "$f")"
done

run_in_home() { env -i HOME="$T" PATH="$PATH" TERM_PROGRAM=ghostty "$@"; }

echo "dry run"
run_in_home bash "$ROOT/install.sh" --yes --dry-run --skip deps,fonts >/dev/null
for f in .zshrc .config/starship.toml .config/btop/btop.conf .claude/settings.json .gitconfig; do
  cmp -s "$T/$f" "$T/orig/$(basename "$f")" || fail "dry run changed $f"
done
[ ! -e "$T/.local/share/tokyonight-oled" ] || fail "dry run created files"
ok "dry run changes nothing"

echo "install"
run_in_home bash "$ROOT/install.sh" --yes --skip deps,fonts >/dev/null
grep -q '# >>> tokyonight-oled >>>' "$T/.zshrc" || fail "zshrc block missing"
grep -q 'export FOO=1' "$T/.zshrc" || fail "user zshrc content lost"
ok "zshrc sourced, user content kept"
cmp -s "$ROOT/starship/starship.toml" "$T/.config/starship.toml" || fail "starship.toml not installed"
[ -f "$T/.config/starship.toml.tokyonight-oled.bak" ] || fail "starship backup missing"
ok "starship installed with backup"
grep -q 'tokyo-night-oled.theme' "$T/.config/btop/btop.conf" || fail "btop theme not set"
grep -q 'update_ms = 1500' "$T/.config/btop/btop.conf" || fail "btop user setting lost"
ok "btop theme set, user settings kept"
grep -q 'delta.gitconfig' < <(HOME="$T" git config --global --get-all include.path) || fail "git include missing"
ok "git delta include added"
jq -e '.model == "opus" and (.statusLine.command | test("statusline-tokyonight-oled"))' "$T/.claude/settings.json" >/dev/null \
  || fail "claude settings wrong"
[ -x "$T/.claude/statusline-tokyonight-oled.sh" ] || fail "statusline script not executable"
ok "claude status line set, other settings kept"
[ -f "$T/.config/ghostty/themes/TokyoNight OLED" ] || fail "ghostty theme missing"
ok "terminal theme installed"

echo "status line"
out="$(printf '%s' '{"model":{"display_name":"Opus"},"context_window":{"used_percentage":50,"context_window_size":200000,"total_input_tokens":80000}}' \
  | COLUMNS=100 "$T/.claude/statusline-tokyonight-oled.sh")"
[ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 2 ] || fail "status line should print 2 lines"
case "$out" in *"50%"*) ;; *) fail "status line missing percentage" ;; esac
ok "status line renders"

echo "reinstall"
run_in_home bash "$ROOT/install.sh" --yes --skip deps,fonts >/dev/null
[ "$(grep -c '# >>> tokyonight-oled >>>' "$T/.zshrc")" = 1 ] || fail "zshrc block duplicated"
[ "$(HOME="$T" git config --global --get-all include.path | grep -c delta.gitconfig)" = 1 ] || fail "git include duplicated"
ok "second install changes nothing"

echo "uninstall"
echo 'alias mine=1' >>"$T/.zshrc"   # something the user added after installing
run_in_home bash "$T/.local/share/tokyonight-oled/uninstall.sh" --yes >/dev/null
for f in .config/starship.toml .config/btop/btop.conf .gitconfig; do
  cmp -s "$T/$f" "$T/orig/$(basename "$f")" || fail "$f not restored"
done
ok "starship, btop and git configs restored byte-for-byte"
# jq may re-indent settings.json, so compare its content
[ "$(jq -S . "$T/.claude/settings.json")" = "$(jq -S . "$T/orig/settings.json")" ] || fail "claude settings not restored"
ok "claude settings restored (previous status line back)"
expected="$(cat "$T/orig/.zshrc"; echo 'alias mine=1')"
[ "$(cat "$T/.zshrc")" = "$expected" ] || fail "zshrc not restored (or user edit lost)"
ok "zshrc restored, later user edit kept"
leftover="$(find "$T" -path "$T/orig" -prune -o \( -name '*tokyonight*' -o -name 'TokyoNight*' \) -print)"
[ -z "$leftover" ] || fail "leftover files: $leftover"
ok "no leftover files"

echo
echo "all $pass checks passed"
