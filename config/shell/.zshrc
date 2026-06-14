# ============================================================================
# Hypr-Setup Zsh Configuration
# Managed by hypr-setup installer — deployed to ~/.zshrc
# ============================================================================

# --- Environment Variables ---------------------------------------------------
export TERMINAL="ghostty"
export EDITOR="nvim"
export VISUAL="nvim"
export PAGER="bat --paging=always"
export MANPAGER="sh -c 'col -bx | bat -l man -p'"

# --- PATH Additions ----------------------------------------------------------
typeset -U path  # Deduplicate PATH entries
path=(
    "$HOME/.local/bin"
    "$HOME/.local/share/mise/shims"
    $path
)
export PATH

# --- Zinit Plugin Manager ----------------------------------------------------
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"

# Auto-install Zinit if not present
if [[ ! -d "$ZINIT_HOME" ]]; then
    print -P "%F{33}▓▒░ Installing Zinit…%f"
    command mkdir -p "$(dirname $ZINIT_HOME)"
    command git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME" && \
        print -P "%F{34}▓▒░ Zinit installed successfully.%f" || \
        print -P "%F{160}▓▒░ Zinit installation failed.%f"
fi

source "${ZINIT_HOME}/zinit.zsh"

# --- Turbo-Mode Deferred Plugin Loading --------------------------------------
# Completions (loaded first so other plugins can use them)
zinit ice wait"0a" lucid blockf atpull'zinit creinstall -q .'
zinit light zsh-users/zsh-completions

# Autosuggestions
zinit ice wait"0b" lucid atload'_zsh_autosuggest_start'
zinit light zsh-users/zsh-autosuggestions

# Syntax highlighting
zinit ice wait"0c" lucid atinit'zicompinit; zicdreplay'
zinit light zdharma-continuum/fast-syntax-highlighting

# fzf-tab (replaces default completion menu with fzf)
zinit ice wait"0d" lucid
zinit light Aloxaf/fzf-tab

# --- Completion Settings -----------------------------------------------------
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always --icons $realpath'
zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'eza -1 --color=always --icons $realpath'

# --- History Settings --------------------------------------------------------
HISTSIZE=50000
SAVEHIST=50000
HISTFILE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history"
[[ -d "${HISTFILE:h}" ]] || mkdir -p "${HISTFILE:h}"
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_SAVE_NO_DUPS
setopt HIST_REDUCE_BLANKS
setopt SHARE_HISTORY
setopt EXTENDED_HISTORY

# --- Key Bindings ------------------------------------------------------------
bindkey -e  # Emacs-style bindings
bindkey '^[[A' history-search-backward
bindkey '^[[B' history-search-forward
bindkey '^[w' kill-region

# --- Source Aliases ----------------------------------------------------------
[[ -f "${ZDOTDIR:-$HOME}/.config/hypr-setup/aliases.zsh" ]] && \
    source "${ZDOTDIR:-$HOME}/.config/hypr-setup/aliases.zsh"

# Fallback: source from same directory as deployed .zshrc
[[ -f "${0:A:h}/aliases.zsh" ]] && source "${0:A:h}/aliases.zsh"

# --- Tool Initializations ----------------------------------------------------
# Zoxide (smart cd replacement)
if command -v zoxide &>/dev/null; then
    eval "$(zoxide init zsh)"
fi

# fzf keybindings and completion
if command -v fzf &>/dev/null; then
    eval "$(fzf --zsh 2>/dev/null)" || {
        [[ -f /usr/share/fzf/key-bindings.zsh ]] && source /usr/share/fzf/key-bindings.zsh
        [[ -f /usr/share/fzf/completion.zsh ]] && source /usr/share/fzf/completion.zsh
    }
fi

# Atuin (shell history sync)
if command -v atuin &>/dev/null; then
    eval "$(atuin init zsh --disable-up-arrow)"
fi

# Starship prompt (load last for best performance)
if command -v starship &>/dev/null; then
    eval "$(starship init zsh)"
fi

# mise (language version manager)
if command -v mise &>/dev/null; then
    eval "$(mise activate zsh)"
fi
