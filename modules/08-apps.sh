#!/bin/bash
#
# Hypr-Setup — Module 08: Application Installation
#
# Installs end-user applications across five categories:
#   1. Browsers: Zen Browser (AUR), Thorium (AUR)
#   2. Editors: Zed (AUR), VS Code + Continue.dev extension, Neovim + LazyVim
#   3. Productivity: Obsidian, Thunar, Yazi
#   4. Media: mpv, imv, Zathura + PDF plugin
#   5. Screenshot: hyprshot (AUR)
#
# Uses install_or_skip for continue-on-failure pattern.
# Verifies each expected binary is on PATH after installation.
# Exit 0 regardless of individual failures.
#
# Requirements: 8.1, 8.2, 8.3, 8.4, 8.5, 8.7, 8.8
#

# ============================================================================
# 1. Browsers — Zen Browser, Thorium
# ============================================================================
log_info "Apps: Installing browsers..."

# AUR packages
install_or_skip "zen-browser-bin"
install_or_skip "thorium-browser-bin"

log_success "Apps: Browser group complete"

# ============================================================================
# 2. Editors — Zed, VS Code + Continue.dev, Neovim + LazyVim
# ============================================================================
log_info "Apps: Installing editors..."

# Zed editor (AUR)
install_or_skip "zed-preview-bin"

# VS Code (official repo package: code)
install_or_skip "code"

# Install Continue.dev extension for VS Code
if command -v code &>/dev/null; then
    log_info "Apps: Installing Continue.dev extension for VS Code..."
    if code --install-extension continue.dev.continue &>/dev/null; then
        log_success "Apps: Continue.dev extension installed"
    else
        log_warn "Apps: Failed to install Continue.dev extension — continuing"
    fi
else
    log_warn "Apps: VS Code binary not found — skipping Continue.dev extension"
fi

# Neovim
install_or_skip "neovim"

# Set up LazyVim configuration
if command -v nvim &>/dev/null; then
    log_info "Apps: Setting up LazyVim configuration for Neovim..."
    NVIM_CONFIG_DIR="${HOME}/.config/nvim"

    if [[ -d "${NVIM_CONFIG_DIR}" ]]; then
        log_info "Apps: Existing Neovim config found — backing up to ${NVIM_CONFIG_DIR}.bak"
        mv "${NVIM_CONFIG_DIR}" "${NVIM_CONFIG_DIR}.bak.$(date +%s)"
    fi

    if git clone https://github.com/LazyVim/starter "${NVIM_CONFIG_DIR}" &>/dev/null; then
        # Remove .git so user can manage their own repo
        rm -rf "${NVIM_CONFIG_DIR}/.git"
        log_success "Apps: LazyVim starter config cloned to ${NVIM_CONFIG_DIR}"
    else
        log_warn "Apps: Failed to clone LazyVim starter — continuing"
    fi
else
    log_warn "Apps: Neovim binary not found — skipping LazyVim setup"
fi

log_success "Apps: Editor group complete"

# ============================================================================
# 3. Productivity — Obsidian, Thunar, Yazi
# ============================================================================
log_info "Apps: Installing productivity tools..."

install_or_skip "obsidian"
install_or_skip "thunar"
install_or_skip "yazi"

log_success "Apps: Productivity group complete"

# ============================================================================
# 4. Media — mpv, imv, Zathura
# ============================================================================
log_info "Apps: Installing media tools..."

install_or_skip "mpv"
install_or_skip "imv"
install_or_skip "zathura"
install_or_skip "zathura-pdf-mupdf"

log_success "Apps: Media group complete"

# ============================================================================
# 5. Screenshot — hyprshot
# ============================================================================
log_info "Apps: Installing screenshot utility..."

# AUR package
install_or_skip "hyprshot"

log_success "Apps: Screenshot group complete"

# ============================================================================
# 6. Verify each expected binary is on PATH
# ============================================================================
log_info "Apps: Verifying installed application binaries..."

# Map of expected binaries to check
EXPECTED_BINARIES=(
    "zen-browser:Zen Browser"
    "thorium-browser:Thorium"
    "zed:Zed"
    "code:VS Code"
    "nvim:Neovim"
    "obsidian:Obsidian"
    "thunar:Thunar"
    "yazi:Yazi"
    "mpv:mpv"
    "imv:imv"
    "zathura:Zathura"
    "hyprshot:hyprshot"
)

VERIFY_PASS=0
VERIFY_FAIL=0

for entry in "${EXPECTED_BINARIES[@]}"; do
    binary="${entry%%:*}"
    label="${entry##*:}"

    if command -v "${binary}" &>/dev/null; then
        log_success "Apps: ✓ ${label} (${binary}) found on PATH"
        ((VERIFY_PASS++))
    else
        log_warn "Apps: ✗ ${label} (${binary}) not found on PATH"
        ((VERIFY_FAIL++))
    fi
done

log_info "Apps: Verification — ${VERIFY_PASS} passed, ${VERIFY_FAIL} failed"

# ============================================================================
# Done — exit 0 regardless of individual failures
# ============================================================================
log_success "Apps: Module complete"
exit 0
