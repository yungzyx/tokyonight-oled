#!/usr/bin/env bash
# Preview the Claude Code status line with sample data, no Claude session needed.
#   tools/statusline-demo.sh [path/to/statusline.sh]
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="${1:-$here/../claude/statusline.sh}"
[ -x "$script" ] || { echo "not executable: $script" >&2; exit 1; }
now=$(date +%s)

MUTED=$'\033[38;2;86;95;137m' BOLD=$'\033[1m' R=$'\033[0m'

# sample CTX% 5H% 7D% CACHE_SECONDS_LEFT
sample() {
  local ctx=$1 h5=$2 d7=$3 cache=$4 size=1000000
  local limit=$(( size * 2 / 5 ))
  cat <<JSON
{
  "model": {"display_name": "Opus 5.5"},
  "effort": {"level": "high"},
  "workspace": {"current_dir": "$PWD"},
  "cost": {"total_cost_usd": 4.2, "total_duration_ms": 2460000,
           "total_lines_added": 412, "total_lines_removed": 37},
  "context_window": {"used_percentage": $ctx, "context_window_size": $size,
                     "total_input_tokens": $(( limit * ctx / 100 ))},
  "rate_limits": {
    "five_hour": {"used_percentage": $h5, "resets_at": $(( now + 8100 ))},
    "seven_day": {"used_percentage": $d7, "resets_at": $(( now + 412000 ))}
  },
  "prompt_cache": {"warm": true, "expires_at": $(( now + cache ))}
}
JSON
}

show() {  # show TITLE COLUMNS JSON
  printf '\n  %s%s%s %s(%s columns)%s\n' "$BOLD" "$1" "$R" "$MUTED" "$2" "$R"
  printf '%s' "$3" | COLUMNS="$2" "$script" | sed 's/^/   /'
}

show "Plenty of room"           90 "$(sample 34 18 9 3300)"
show "Getting close to limits"  90 "$(sample 88 84 63 240)"
show "Narrow pane"              62 "$(sample 52 41 12 1800)"
echo
