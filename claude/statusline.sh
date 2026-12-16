#!/bin/bash
# tokyonight-oled — Claude Code status line
# Tokyo Night, OLED friendly (text only, no filled backgrounds).
# Responsive: uses the richest layout that fits the pane ($COLUMNS from Claude Code).
#
#   line 1: model · effort │ dir  branch git-status │ time · lines changed · cost* │ cache
#   line 2: context bar │ 5-hour limit │ 7-day limit
#   * cost is only shown without subscription rate limits (i.e. API billing)
#
# Written for speed: helpers return through $REPLY instead of $(subshells),
# and layouts are built one at a time until one fits.

# UTF-8 locale so ${#s} counts characters, not bytes (macOS lacks C.UTF-8 on older
# releases; many Linux systems lack en_US.UTF-8).
case $OSTYPE in darwin*) export LC_ALL=en_US.UTF-8 ;; *) export LC_ALL=C.UTF-8 ;; esac
input=$(cat)

# Inside an Orca pane, keep Orca's own status line.
if [ -n "${ORCA_PANE_KEY-}${ORCA_AGENT_PANE-}" ] && [ -x "$HOME/.orca/agent-hooks/claude-statusline.sh" ]; then
  printf '%s' "$input" | /bin/sh "$HOME/.orca/agent-hooks/claude-statusline.sh"
  exit 0
fi

# ── Tokyo Night palette ─────────────────────────────────
E=$'\033'
R="${E}[0m" B="${E}[1m"
FG="${E}[38;2;192;202;245m" MUTED="${E}[38;2;86;95;137m" DIM="${E}[38;2;59;66;97m"
BLUE="${E}[38;2;122;162;247m" CYAN="${E}[38;2;125;207;255m" PURPLE="${E}[38;2;187;154;247m"
GREEN="${E}[38;2;158;206;106m" YELLOW="${E}[38;2;224;175;104m" RED="${E}[38;2;247;118;142m"
SEP=" ${DIM}│$R " DOT=" ${MUTED}·$R "

# ── Read session data (one jq call; unit separator keeps empty fields) ──
IFS=$'\x1f' read -r MODEL EFFORT DIR COST DUR ADD DEL CTX_PCT CTX_USED CTX_SIZE \
  H5 H5_RESET D7 D7_RESET CACHE_WARM CACHE_EXP < <(
  jq -r '[
    (.model.display_name // "Claude"),
    (.effort.level // ""),
    (.workspace.current_dir // .cwd // ""),
    (.cost.total_cost_usd // 0),
    ((.cost.total_duration_ms // 0) | floor),
    (.cost.total_lines_added // 0),
    (.cost.total_lines_removed // 0),
    ((.context_window.used_percentage // 0) | floor),
    ((.context_window.total_input_tokens //
      ((.context_window.current_usage // {}) | ((.input_tokens // 0) + (.cache_creation_input_tokens // 0) + (.cache_read_input_tokens // 0)))) | floor),
    (.context_window.context_window_size // 0),
    (.rate_limits.five_hour.used_percentage // "" | if . == "" then . else floor end),
    (.rate_limits.five_hour.resets_at // "" | if . == "" then . else floor end),
    (.rate_limits.seven_day.used_percentage // "" | if . == "" then . else floor end),
    (.rate_limits.seven_day.resets_at // "" | if . == "" then . else floor end),
    (.prompt_cache.warm | if . == null then "" else tostring end),
    (.prompt_cache.expires_at // "" | if . == "" then . else floor end)
  ] | map(tostring) | join("\u001f")' <<<"$input"
)
: "${DUR:=0}" "${ADD:=0}" "${DEL:=0}" "${CTX_PCT:=0}" "${CTX_USED:=0}" "${CTX_SIZE:=0}"

NOW=$(date +%s)
# Usable width: terminal minus 4 columns of Claude Code spacing, minus 2×padding(1).
MAXW=$(( ${COLUMNS:-120} - 6 ))

# ── Helpers (all return via REPLY) ──────────────────────
level() {  # colour for a percentage
  if   (( $1 >= 85 )); then REPLY=$RED
  elif (( $1 >= 60 )); then REPLY=$YELLOW
  else REPLY=$GREEN; fi
}

bar() {  # bar PCT WIDTH
  local p=$1 w=$2 f i out
  (( p > 100 )) && p=100
  f=$(( (p * w + 50) / 100 ))
  level "$p"; out=$REPLY
  for (( i = 0; i < w; i++ )); do
    (( i == f )) && out+=$DIM
    out+="━"
  done
  REPLY="$out$R"
}

k() {  # 123456 -> 123k
  local n=$1
  if   (( n >= 1000000 )); then REPLY="$((n / 1000000)).$(( (n % 1000000) / 100000 ))M"
  elif (( n >= 1000 ));    then REPLY="$((n / 1000))k"
  else REPLY=$n; fi
}

span() {  # seconds -> 3d4h / 2h05m / 12m
  local s=$1
  (( s < 0 )) && s=0
  if   (( s >= 86400 )); then REPLY="$((s / 86400))d$(( (s % 86400) / 3600 ))h"
  elif (( s >= 3600 ));  then printf -v REPLY '%dh%02dm' $((s / 3600)) $(( (s % 3600) / 60 ))
  else REPLY="$((s / 60))m"; fi
}

join() {  # join SEPARATOR PARTS... (skips empty parts)
  local sep=$1 out="" s; shift
  for s in "$@"; do [ -n "$s" ] && out+="${out:+$sep}$s"; done
  REPLY=$out
}

fits() {  # does the visible text (colour codes stripped) fit the pane?
  # A plain loop: extglob ${s//...} patterns are very slow in macOS's bash 3.2.
  local s=$1 out=""
  while [[ $s == *"${E}["* ]]; do
    out+=${s%%"${E}["*}
    s=${s#*"${E}["}
    s=${s#*m}
  done
  out+=$s
  (( ${#out} <= MAXW ))
}

# ── Line 1 pieces ───────────────────────────────────────
P_MODEL="$B$PURPLE$MODEL$R"
P_EFFORT=""; [ -n "$EFFORT" ] && P_EFFORT="$CYAN$EFFORT$R"

SHORT_DIR="${DIR/#$HOME/~}"
P_DIR="$BLUE ${SHORT_DIR##*/}$R"

P_BRANCH="" P_GIT=""
if [ -n "$DIR" ] && GS=$(git -C "$DIR" --no-optional-locks status --porcelain=v1 -b 2>/dev/null); then
  HEAD_LINE=${GS%%$'\n'*}
  BRANCH=${HEAD_LINE#\#\# }; BRANCH=${BRANCH%%...*}; BRANCH=${BRANCH%% *}
  [[ $HEAD_LINE == *"No commits yet on "* ]] && BRANCH=${HEAD_LINE##* }
  P_BRANCH="${MUTED}on$R $PURPLE $BRANCH$R"
  STAGED=0 MODIFIED=0 UNTRACKED=0
  while IFS= read -r l; do
    [[ $l == "##"* || -z $l ]] && continue
    if [[ $l == "??"* ]]; then (( UNTRACKED++ )); continue; fi
    [[ ${l:0:1} != " " ]] && (( STAGED++ ))
    [[ ${l:1:1} != " " ]] && (( MODIFIED++ ))
  done <<<"$GS"
  G=""
  (( STAGED ))    && G+="+$STAGED "
  (( MODIFIED ))  && G+="!$MODIFIED "
  (( UNTRACKED )) && G+="?$UNTRACKED "
  [[ $HEAD_LINE =~ ahead\ ([0-9]+) ]]  && G+="⇡${BASH_REMATCH[1]} "
  [[ $HEAD_LINE =~ behind\ ([0-9]+) ]] && G+="⇣${BASH_REMATCH[1]} "
  [ -n "$G" ] && P_GIT="$YELLOW${G% }$R"
fi

span $(( DUR / 1000 )); P_TIME="$FG$REPLY$R"
P_LINES=""; (( ADD > 0 || DEL > 0 )) && P_LINES="$GREEN+$ADD$R $RED-$DEL$R"
# Cost is a list-price estimate; only meaningful on API billing (no subscription limits).
P_COST=""; [ -z "$H5$D7" ] && printf -v P_COST '%s$%.2f%s' "$MUTED" "$COST" "$R"

P_CACHE=""
if [ "$CACHE_WARM" = "true" ] && [ -n "$CACHE_EXP" ]; then
  LEFT=$(( CACHE_EXP - NOW ))
  span "$LEFT"
  if   (( LEFT > 300 )); then P_CACHE="${MUTED}cache$R $CYAN$REPLY$R"
  elif (( LEFT > 0 ));   then P_CACHE="${MUTED}cache$R $YELLOW$REPLY$R"
  else P_CACHE="${MUTED}cache cold$R"; fi
elif [ "$CACHE_WARM" = "false" ]; then
  P_CACHE="${MUTED}cache cold$R"
fi

WHERE="$P_DIR${P_BRANCH:+ $P_BRANCH}${P_GIT:+ $P_GIT}"
join "$DOT" "$P_MODEL" "$P_EFFORT"; HEAD=$REPLY

line1() {  # line1 LAYOUT (0 = richest)
  case $1 in
    0) join "$DOT" "$P_TIME" "$P_LINES" "$P_COST"; join "$SEP" "$HEAD" "$WHERE" "$REPLY" "$P_CACHE" ;;
    1) join "$DOT" "$P_TIME" "$P_LINES";           join "$SEP" "$HEAD" "$WHERE" "$REPLY" "$P_CACHE" ;;
    2) join "$SEP" "$HEAD" "$WHERE" "$P_TIME" "$P_CACHE" ;;
    3) join "$SEP" "$P_MODEL" "$WHERE" "$P_CACHE" ;;
    4) join "$SEP" "$P_MODEL" "$P_DIR${P_BRANCH:+ $P_BRANCH}" "$P_CACHE" ;;
    5) join "$SEP" "$P_MODEL" "$P_DIR" ;;
    *) REPLY=$P_MODEL ;;
  esac
}

# ── Line 2 pieces ───────────────────────────────────────
# used_percentage is measured against the auto-compact point, so derive that limit.
LIMIT=$CTX_SIZE
(( CTX_PCT > 0 && CTX_USED > 0 )) && LIMIT=$(( CTX_USED * 100 / CTX_PCT ))
k "$CTX_USED"; USED_K=$REPLY
k "$LIMIT";    LIMIT_K=$REPLY

ctx() {  # ctx BARWIDTH VERBOSE
  local s="${MUTED}ctx$R"
  (( $1 > 0 )) && { bar "$CTX_PCT" "$1"; s+=" $REPLY"; }
  level "$CTX_PCT"; s+=" $REPLY$CTX_PCT%$R"
  if (( CTX_PCT >= 85 )); then s+=" ${RED}⚠ compact soon$R"
  elif (( $2 )); then s+=" $MUTED$USED_K/$LIMIT_K → compact$R"; fi
  REPLY=$s
}

lim() {  # lim NAME PCT RESET BARWIDTH SHOW_RESET
  [ -z "$2" ] && { REPLY=""; return; }
  local p=$2 s="$MUTED$1$R" col
  (( $4 > 0 )) && { bar "$p" "$4"; s+=" $REPLY"; }
  level "$p"; col=$REPLY; s+=" $col$p%$R"
  if [ -n "$3" ]; then
    span $(( $3 - NOW ))
    if   (( p >= 80 )); then s+=" ${col}⚠ resets $REPLY$R"
    elif (( $5 ));      then s+=" ${MUTED}↻ $REPLY$R"; fi
  fi
  REPLY=$s
}

line2() {  # line2 LAYOUT (0 = richest)
  local c h d
  case $1 in
    0) ctx 20 1; c=$REPLY; lim 5h "$H5" "$H5_RESET" 10 1; h=$REPLY; lim 7d "$D7" "$D7_RESET" 10 1; d=$REPLY ;;
    1) ctx 14 1; c=$REPLY; lim 5h "$H5" "$H5_RESET" 8 1;  h=$REPLY; lim 7d "$D7" "$D7_RESET" 8 1;  d=$REPLY ;;
    2) ctx 12 1; c=$REPLY; lim 5h "$H5" "$H5_RESET" 6 1;  h=$REPLY; lim 7d "$D7" "$D7_RESET" 6 0;  d=$REPLY ;;
    3) ctx 10 1; c=$REPLY; lim 5h "$H5" "$H5_RESET" 6 1;  h=$REPLY; lim 7d "$D7" "$D7_RESET" 0 0;  d=$REPLY ;;
    4) ctx 10 0; c=$REPLY; lim 5h "$H5" "$H5_RESET" 6 1;  h=$REPLY; lim 7d "$D7" "$D7_RESET" 0 0;  d=$REPLY ;;
    5) ctx 8 0;  c=$REPLY; lim 5h "$H5" "$H5_RESET" 4 1;  h=$REPLY; lim 7d "$D7" "$D7_RESET" 0 0;  d=$REPLY ;;
    6) ctx 8 0;  c=$REPLY; lim 5h "$H5" "$H5_RESET" 0 1;  h=$REPLY  # 7d only once it matters
       d=""; (( ${D7:-0} >= 50 )) && { lim 7d "$D7" "$D7_RESET" 0 0; d=$REPLY; } ;;
    7) ctx 6 0;  c=$REPLY; lim 5h "$H5" "$H5_RESET" 0 0;  h=$REPLY; d="" ;;
    *) ctx 0 0;  c=$REPLY; lim 5h "$H5" "$H5_RESET" 0 0;  h=$REPLY; d="" ;;
  esac
  join "$SEP" "$c" "$h" "$d"
}

pick() {  # pick FUNC LAST — first layout that fits, else the last one
  local i
  for (( i = 0; i < $2; i++ )); do "$1" "$i"; fits "$REPLY" && return; done
  "$1" "$2"
}

pick line1 6; L1=$REPLY
pick line2 8; L2=$REPLY
printf '%s\n%s\n' "$L1" "$L2"
