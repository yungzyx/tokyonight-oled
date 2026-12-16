#!/usr/bin/env bash
# Print the TokyoNight OLED palette as swatches (needs a 24-bit colour terminal).
set -euo pipefail

names=(black red green yellow blue magenta cyan white)
normal=(15161e f7768e 9ece6a e0af68 7aa2f7 bb9af7 7dcfff a9b1d6)
bright=(414868 f7768e 9ece6a e0af68 7aa2f7 bb9af7 7dcfff c0caf5)

rgb() { printf '%d;%d;%d' "0x${1:0:2}" "0x${1:2:2}" "0x${1:4:2}"; }
fg()  { printf '\033[38;2;%sm' "$(rgb "$1")"; }
bg()  { printf '\033[48;2;%sm' "$(rgb "$1")"; }
R=$'\033[0m'
MUTED=$(fg 565f89); TEXT=$(fg c0caf5); BOLD=$'\033[1m'

swatch() {  # swatch HEX LABEL
  printf '  %s      %s %s%-8s%s %s#%s%s' "$(bg "$1")" "$R" "$TEXT" "$2" "$R" "$MUTED" "$1" "$R"
}

echo
printf '  %s%sTokyoNight OLED%s  %sTokyo Night on a true-black background%s\n\n' "$BOLD" "$(fg 7aa2f7)" "$R" "$MUTED" "$R"
printf '  %s%-26s%-26s%s\n' "$MUTED" "normal" "bright" "$R"
for i in 0 1 2 3 4 5 6 7; do
  swatch "${normal[$i]}" "${names[$i]}"; printf '   '
  swatch "${bright[$i]}" "${names[$i]}"; echo
done
echo
printf '  %s%-26s%s\n' "$MUTED" "ui" "$R"
swatch 000000 bg;        printf '   '; swatch c0caf5 fg;    echo
swatch 283457 select;    printf '   '; swatch 565f89 comment; echo
swatch ff9e64 orange;    printf '   '; swatch 3b4261 border;  echo
echo
