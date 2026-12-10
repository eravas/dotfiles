# Lean interactive Zsh config (Arch Linux)
# ~/.local/bin first, whatever started this shell
typeset -U path
path=("$HOME/.local/bin" $path)

export EDITOR="nvim"
export VISUAL="nvim"

export CMAKE_EXPORT_COMPILE_COMMANDS=ON

# foot reads its config once, so a window opened after the palette changed prints the colours itself
[[ $TERM == foot* && -s ~/.config/foot/sequences ]] && printf '%s' "$(<~/.config/foot/sequences)"

# History
mkdir -p "${XDG_STATE_HOME:-$HOME/.local/state}/zsh"
HISTFILE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history"
HISTSIZE=10000
SAVEHIST=10000
setopt SHARE_HISTORY HIST_IGNORE_DUPS HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS

# Navigation & ergonomics
setopt AUTO_CD INTERACTIVE_COMMENTS

# Completion with interactive menu
autoload -Uz compinit
compinit -d "${XDG_CACHE_HOME:-$HOME/.cache}/zcompdump"
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'

# Prefix history search on Up / Down arrows
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey "^[[A" up-line-or-beginning-search
bindkey "^[[B" down-line-or-beginning-search
bindkey "^[OA" up-line-or-beginning-search
bindkey "^[OB" down-line-or-beginning-search

# Clean native prompt with git branch on the right
autoload -Uz vcs_info
precmd() { vcs_info }
zstyle ':vcs_info:git:*' formats '%F{244}(%b)%f'
setopt PROMPT_SUBST
PROMPT='%F{202}%n%f %F{33}%~%f %(?.%F{244}❯%f.%F{197}❯%f) '
RPROMPT='${vcs_info_msg_0_}%(?.. %F{197}[%?]%f)'

# Yazi wrapper: press q to exit into the navigated directory (Q to stay)
function y() {
  local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
  yazi "$@" --cwd-file="$tmp"
  IFS= read -r -d '' cwd < "$tmp"
  [ -n "$cwd" ] && [ "$cwd" != "$PWD" ] && builtin cd -- "$cwd"
  rm -f -- "$tmp"
}

# Arch official plugins (syntax highlighting must be sourced last)
[ -f /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ] && \
  source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
[ -f /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ] && \
  source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

# fzf Ctrl+R fuzzy history search (if installed)
[ -f /usr/share/fzf/key-bindings.zsh ] && source /usr/share/fzf/key-bindings.zsh
[ -f /usr/share/fzf/completion.zsh ] && source /usr/share/fzf/completion.zsh
