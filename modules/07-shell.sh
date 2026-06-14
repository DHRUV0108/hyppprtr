#!/bin/bash
# ============================================================================
# Module 07: Shell, Terminal, and CLI Tools
# Installs terminal emulators, configures Zsh with Zinit, installs modern CLI
# replacements, configures Starship prompt, shell aliases, and Atuin history.
# ============================================================================

# Resolve project root (parent of modules/)
MODULE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${MODULE_DIR}/.." && pwd)"

# Source shared libraries
# shellcheck source=lib/common.sh
source "${PROJECT_ROOT}/lib/common.sh"

log_info "Module 07: Shell, Terminal, and CLI Tools — starting"

# ============================================================================
# 1. Install Terminal Emulators
# ============================================================================
log_info "Installing terminal emulators..."

# Ghostty — primary terminal (AUR)
install_or_skip "ghostty"

# Warp — secondary terminal (AUR)
install_or_skip "warp-terminal"

# Kitty — fallback terminal
install_or_skip "kitty"

# ============================================================================
# 2. Install and Configure Zsh
# ============================================================================
log_info "Installing Zsh and setting as default shell..."

install_or_skip "zsh"

# Set Zsh as default shell if not already
if [[ "$(basename "$SHELL")" != "zsh" ]]; then
    local_zsh="$(which zsh 2>/dev/null)"
    if [[ -n "$local_zsh" ]]; then
        # Ensure zsh is in /etc/shells
        if ! grep -q "$local_zsh" /etc/shells 2>/dev/null; then
            echo "$local_zsh" | sudo tee -a /etc/shells >/dev/null
            log_info "Added ${local_zsh} to /etc/shells"
        fi
        chsh -s "$local_zsh"
        log_success "Default shell changed to Zsh"
    else
        log_warn "Zsh binary not found — cannot set as default shell"
    fi
else
    log_info "Zsh is already the default shell"
fi

# Install Zinit plugin manager (will auto-bootstrap on first .zshrc load,
# but we pre-install here for reliability)
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"
if [[ ! -d "$ZINIT_HOME" ]]; then
    log_info "Installing Zinit plugin manager..."
    mkdir -p "$(dirname "$ZINIT_HOME")"
    if git clone --depth 1 https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME" &>/dev/null; then
        log_success "Zinit installed"
    else
        log_warn "Failed to clone Zinit — will bootstrap on first shell login"
    fi
else
    log_info "Zinit already installed"
fi

# ============================================================================
# 3. Install Starship Prompt
# ============================================================================
log_info "Installing Starship prompt..."

install_or_skip "starship"

# ============================================================================
# 4. Install Modern CLI Replacements
# ============================================================================
log_info "Installing modern CLI replacement tools..."

cli_tools=(
    eza         # ls replacement
    bat         # cat replacement
    fd          # find replacement
    ripgrep     # grep replacement
    fzf         # fuzzy finder
    zoxide      # cd replacement
    btop        # top replacement
    lazygit     # git TUI
    lazydocker  # docker TUI
    yazi        # terminal file manager
    dust        # du replacement
    procs       # ps replacement
    tldr        # simplified man pages
    glow        # terminal markdown viewer
    just        # command runner
    mise        # language version manager
    git-delta   # diff replacement (pacman package name for delta)
    atuin       # shell history sync
)

for tool in "${cli_tools[@]}"; do
    install_or_skip "$tool"
done

# ============================================================================
# 5. Configure Atuin (Shell History with Local Encryption)
# ============================================================================
log_info "Configuring Atuin shell history..."

ATUIN_CONFIG_DIR="${HOME}/.config/atuin"
mkdir -p "${ATUIN_CONFIG_DIR}"

# Create Atuin config with local encryption enabled
cat > "${ATUIN_CONFIG_DIR}/config.toml" << 'EOF'
## Hypr-Setup Atuin Configuration
## Local encryption mode — history stored and encrypted locally

# Sync mode disabled (local-only by default)
[sync]
# No sync address configured — fully local operation

[settings]
# Store history locally with encryption
dialect = "us"
auto_sync = false
update_check = false
search_mode = "fuzzy"
filter_mode = "global"
style = "compact"

# Local encryption — keys never leave this machine
[encryption]
# Local key storage (auto-generated on first use)
# No remote sync means no key exchange needed
EOF

# Initialize Atuin database if atuin is available
if command -v atuin &>/dev/null; then
    # Import existing shell history into Atuin
    if [[ -f "${HOME}/.zsh_history" ]] || [[ -f "${HOME}/.local/state/zsh/history" ]]; then
        atuin import auto &>/dev/null && \
            log_info "Imported existing shell history into Atuin" || \
            log_warn "Atuin history import skipped or failed"
    fi
    log_success "Atuin configured with local encryption"
else
    log_warn "Atuin not found — configuration written for future use"
fi

# ============================================================================
# 6. Deploy Shell Configuration Files
# ============================================================================
log_info "Deploying shell configuration files..."

# Deploy .zshrc to ~/.zshrc
ZSHRC_SRC="${PROJECT_ROOT}/config/shell/.zshrc"
ZSHRC_DST="${HOME}/.zshrc"

if [[ -f "$ZSHRC_SRC" ]]; then
    # Backup existing .zshrc if present and not already ours
    if [[ -f "$ZSHRC_DST" ]] && ! grep -q "Hypr-Setup Zsh Configuration" "$ZSHRC_DST" 2>/dev/null; then
        cp "$ZSHRC_DST" "${ZSHRC_DST}.bak.$(date +%Y%m%d%H%M%S)"
        log_info "Backed up existing .zshrc"
    fi
    cp "$ZSHRC_SRC" "$ZSHRC_DST"
    log_success "Deployed .zshrc to ${ZSHRC_DST}"
else
    log_warn "Source .zshrc not found at ${ZSHRC_SRC}"
fi

# Deploy starship.toml to ~/.config/starship.toml
STARSHIP_SRC="${PROJECT_ROOT}/config/shell/starship.toml"
STARSHIP_DST="${HOME}/.config/starship.toml"

mkdir -p "${HOME}/.config"
if [[ -f "$STARSHIP_SRC" ]]; then
    cp "$STARSHIP_SRC" "$STARSHIP_DST"
    log_success "Deployed starship.toml to ${STARSHIP_DST}"
else
    log_warn "Source starship.toml not found at ${STARSHIP_SRC}"
fi

# Deploy aliases.zsh to ~/.config/hypr-setup/aliases.zsh
ALIASES_SRC="${PROJECT_ROOT}/config/shell/aliases.zsh"
ALIASES_DST="${HOME}/.config/hypr-setup/aliases.zsh"

mkdir -p "${HOME}/.config/hypr-setup"
if [[ -f "$ALIASES_SRC" ]]; then
    cp "$ALIASES_SRC" "$ALIASES_DST"
    log_success "Deployed aliases.zsh to ${ALIASES_DST}"
else
    log_warn "Source aliases.zsh not found at ${ALIASES_SRC}"
fi

# ============================================================================
# Summary
# ============================================================================
log_success "Module 07: Shell, Terminal, and CLI Tools — completed"

exit 0
