# tokyonight-oled — zsh setup
# https://github.com/yungzyx/tokyonight-oled
#
# Sourced from ~/.zshrc by the installer. Everything here is optional and
# guarded: a tool that isn't installed is simply skipped.
#
# Opt-outs (set before this file is sourced):
#   TOKYONIGHT_OLED_NO_ALIASES=1   keep ls/cat/grep etc. untouched
#   TOKYONIGHT_OLED_NO_OPTIONS=1   keep your own history/completion/keybinding setup

# ─── Locate Homebrew (macOS or Linuxbrew), if present ─────────────────
if [[ -z $HOMEBREW_PREFIX ]]; then
  for _tno_p in /opt/homebrew /usr/local /home/linuxbrew/.linuxbrew "$HOME/.linuxbrew"; do
    [[ -x $_tno_p/bin/brew ]] && { HOMEBREW_PREFIX=$_tno_p; break; }
  done
  [[ -z $HOMEBREW_PREFIX ]] && (( $+commands[brew] )) && HOMEBREW_PREFIX=$(brew --prefix 2>/dev/null)
  unset _tno_p
fi
[[ -n $HOMEBREW_PREFIX && -d $HOMEBREW_PREFIX/bin && ":$PATH:" != *":$HOMEBREW_PREFIX/bin:"* ]] \
  && export PATH="$HOMEBREW_PREFIX/bin:$PATH"

# source the first file that exists
_tno_source_first() { local f; for f in "$@"; do [[ -r $f ]] && { source "$f"; return 0; }; done; return 1; }

# ─── Shell options, history, completion, keys ────────────────────────
if [[ -z $TOKYONIGHT_OLED_NO_OPTIONS ]]; then
  HISTFILE=${HISTFILE:-$HOME/.zsh_history}
  HISTSIZE=50000
  SAVEHIST=50000
  setopt EXTENDED_HISTORY HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE \
         HIST_REDUCE_BLANKS SHARE_HISTORY INC_APPEND_HISTORY
  setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS INTERACTIVE_COMMENTS NO_BEEP

  [[ -n $HOMEBREW_PREFIX ]] && fpath=("$HOMEBREW_PREFIX/share/zsh/site-functions" $fpath)
  autoload -Uz compinit && compinit -C -d "${ZDOTDIR:-$HOME}/.zcompdump"
  zstyle ':completion:*' menu select
  zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|=*' 'l:|=* r:|=*'
  zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
  zstyle ':completion:*:descriptions' format '%F{magenta}-- %d --%f'
  zstyle ':completion:*' group-name ''

  bindkey -e
  autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
  zle -N up-line-or-beginning-search
  zle -N down-line-or-beginning-search
  bindkey '^[[A' up-line-or-beginning-search     # ↑  history search by prefix
  bindkey '^[[B' down-line-or-beginning-search   # ↓
  bindkey '^[[1;3D' backward-word                # ⌥← / Alt←
  bindkey '^[[1;3C' forward-word                 # ⌥→ / Alt→
fi

# ─── Tokyo Night colours for CLI tools ───────────────────────────────
export CLICOLOR=1
export BAT_THEME="${BAT_THEME:-ansi}"
export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:+$FZF_DEFAULT_OPTS }
  --height 50% --layout=reverse --border=rounded --info=inline
  --prompt='❯ ' --pointer='▶' --marker='✓'
  --color=bg+:#283457,bg:-1,spinner:#7dcfff,hl:#7aa2f7
  --color=fg:#c0caf5,header:#ff9e64,info:#7dcfff,pointer:#bb9af7
  --color=marker:#9ece6a,fg+:#c0caf5,prompt:#7aa2f7,hl+:#7aa2f7
  --color=border:#3b4261"
(( $+commands[bat] )) && export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:300 {} 2>/dev/null'"
(( $+commands[eza] )) && export FZF_ALT_C_OPTS="--preview 'eza --tree --level=2 --icons --color=always {}'"

# ─── Aliases ─────────────────────────────────────────────────────────
if [[ -z $TOKYONIGHT_OLED_NO_ALIASES ]]; then
  if (( $+commands[eza] )); then
    alias ls='eza --icons --group-directories-first'
    alias ll='eza -l --icons --git --group-directories-first --time-style=relative'
    alias la='eza -la --icons --git --group-directories-first --time-style=relative'
    alias lt='eza --tree --level=2 --icons'
  fi
  if (( $+commands[bat] )); then
    alias cat='bat --paging=never --style=plain'
    alias catn='bat --paging=never'
  elif (( $+commands[batcat] )); then          # Debian/Ubuntu package name
    alias bat='batcat'
    alias cat='batcat --paging=never --style=plain'
  fi
  alias ..='cd ..'
  alias ...='cd ../..'
  alias grep='grep --color=auto'
  alias gs='git status -sb'
  alias gl='git log --oneline --graph --decorate -20'
fi

# ─── Tools ───────────────────────────────────────────────────────────
(( $+commands[fzf] ))      && source <(fzf --zsh 2>/dev/null)   # Ctrl-R / Ctrl-T / Alt-C
(( $+commands[zoxide] ))   && eval "$(zoxide init zsh)"        # z <dir>
(( $+commands[starship] )) && eval "$(starship init zsh)"

# ─── Plugins (syntax highlighting must load last) ────────────────────
_tno_plugin_dirs=(
  ${HOMEBREW_PREFIX:+$HOMEBREW_PREFIX/share}
  /usr/share /usr/share/zsh/plugins /usr/local/share
)

if _tno_source_first ${^_tno_plugin_dirs}/zsh-autosuggestions/zsh-autosuggestions.zsh; then
  ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=#565f89'
  ZSH_AUTOSUGGEST_STRATEGY=(history completion)
fi

if _tno_source_first ${^_tno_plugin_dirs}/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; then
  typeset -gA ZSH_HIGHLIGHT_STYLES
  ZSH_HIGHLIGHT_STYLES[command]='fg=#7aa2f7'
  ZSH_HIGHLIGHT_STYLES[builtin]='fg=#bb9af7'
  ZSH_HIGHLIGHT_STYLES[alias]='fg=#7dcfff'
  ZSH_HIGHLIGHT_STYLES[function]='fg=#7dcfff'
  ZSH_HIGHLIGHT_STYLES[unknown-token]='fg=#f7768e'
  ZSH_HIGHLIGHT_STYLES[path]='fg=#c0caf5,underline'
  ZSH_HIGHLIGHT_STYLES[single-quoted-argument]='fg=#9ece6a'
  ZSH_HIGHLIGHT_STYLES[double-quoted-argument]='fg=#9ece6a'
  ZSH_HIGHLIGHT_STYLES[comment]='fg=#565f89'
fi

unset _tno_plugin_dirs
unfunction _tno_source_first
