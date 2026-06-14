# ============================================================================
# Hypr-Setup Shell Aliases
# Managed by hypr-setup installer — sourced from .zshrc
# Maps legacy commands to modern CLI replacements
# ============================================================================

# --- ls → eza ----------------------------------------------------------------
if command -v eza &>/dev/null; then
    alias ls='eza --icons --color=always --group-directories-first'
    alias ll='eza -lh --icons --color=always --group-directories-first'
    alias la='eza -lah --icons --color=always --group-directories-first'
    alias lt='eza --tree --icons --color=always --level=2'
    alias tree='eza --tree --icons --color=always'
    alias l='eza -1 --icons --color=always'
fi

# --- cat → bat ---------------------------------------------------------------
if command -v bat &>/dev/null; then
    alias cat='bat --paging=never --style=plain'
    alias catp='bat --paging=always'
    alias catl='bat --paging=never'
fi

# --- find → fd ---------------------------------------------------------------
if command -v fd &>/dev/null; then
    alias find='fd'
    alias ff='fd --type f'
    alias fdir='fd --type d'
fi

# --- grep → ripgrep ----------------------------------------------------------
if command -v rg &>/dev/null; then
    alias grep='rg'
    alias rgi='rg --ignore-case'
    alias rgf='rg --files-with-matches'
fi

# --- du → dust ---------------------------------------------------------------
if command -v dust &>/dev/null; then
    alias du='dust'
fi

# --- ps → procs --------------------------------------------------------------
if command -v procs &>/dev/null; then
    alias ps='procs'
fi

# --- top → btop --------------------------------------------------------------
if command -v btop &>/dev/null; then
    alias top='btop'
fi

# --- diff → delta ------------------------------------------------------------
if command -v delta &>/dev/null; then
    alias diff='delta'
fi

# --- cd → zoxide -------------------------------------------------------------
if command -v zoxide &>/dev/null; then
    alias cd='z'
    alias cdi='zi'
fi

# --- Additional Useful Aliases -----------------------------------------------

# Git shortcuts
alias g='git'
alias gs='git status'
alias ga='git add'
alias gc='git commit'
alias gp='git push'
alias gl='git log --oneline --graph --decorate -20'
alias gd='git diff'
alias gco='git checkout'
alias gb='git branch'

# Lazygit / Lazydocker
if command -v lazygit &>/dev/null; then
    alias lg='lazygit'
fi
if command -v lazydocker &>/dev/null; then
    alias ld='lazydocker'
fi

# Yazi file manager (with shell integration for cwd change)
if command -v yazi &>/dev/null; then
    function y() {
        local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
        yazi "$@" --cwd-file="$tmp"
        if cwd="$(command cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
            builtin cd -- "$cwd"
        fi
        rm -f -- "$tmp"
    }
fi

# Quick system info
alias sysinfo='fastfetch'
alias myip='curl -s https://ifconfig.me'
alias ports='ss -tulnp'
alias mem='free -h'
alias disk='df -h'

# Safety nets
alias rm='rm -i'
alias mv='mv -i'
alias cp='cp -i'
alias mkdir='mkdir -pv'

# Miscellaneous
alias cls='clear'
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias reload='source ~/.zshrc'
alias path='echo $PATH | tr ":" "\n"'
alias weather='curl -s "wttr.in?format=3"'
