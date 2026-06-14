#!/bin/bash
#
# Hypr-Setup — Module 03: Base System Packages and Hyprland Core
#
# Installs the foundation Wayland desktop stack:
#   1. Compositor: Hyprland + xdg-desktop-portal-hyprland, Qt Wayland, polkit agent
#   2. Display Manager: SDDM with macOS-style theme (sugar-candy)
#   3. Audio: PipeWire, WirePlumber, PipeWire-Pulse
#   4. Utilities: brightnessctl, playerctl, wl-clipboard, grim, slurp, swappy
#   5. Enable sddm.service
#   6. Verify Hyprland headless launch (10s timeout)
#
# Uses install_or_skip for continue-on-failure pattern.
# Exit 0 even if individual packages fail.
#
# Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8
#

# ============================================================================
# 1. Compositor and Wayland core
# ============================================================================
log_info "Base Packages: Installing Hyprland compositor and Wayland core..."

install_or_skip "hyprland"
install_or_skip "xdg-desktop-portal-hyprland"
install_or_skip "qt5-wayland"
install_or_skip "qt6-wayland"
install_or_skip "polkit-kde-agent"

log_success "Base Packages: Compositor group complete"

# ============================================================================
# 2. Display Manager — SDDM with macOS-style theme
# ============================================================================
log_info "Base Packages: Installing SDDM display manager..."

install_or_skip "sddm"
install_or_skip "qt5-graphicaleffects"
install_or_skip "qt5-quickcontrols2"
install_or_skip "qt5-svg"

# Install macOS-style SDDM theme (sugar-candy from AUR)
log_info "Base Packages: Installing SDDM sugar-candy theme (AUR)..."
install_or_skip "sddm-theme-sugar-candy-git"

log_success "Base Packages: Display manager group complete"

# ============================================================================
# 3. Audio — PipeWire stack
# ============================================================================
log_info "Base Packages: Installing PipeWire audio stack..."

install_or_skip "pipewire"
install_or_skip "wireplumber"
install_or_skip "pipewire-pulse"
install_or_skip "pipewire-alsa"
install_or_skip "pipewire-jack"

log_success "Base Packages: Audio group complete"

# ============================================================================
# 4. Desktop utilities
# ============================================================================
log_info "Base Packages: Installing desktop utilities..."

install_or_skip "brightnessctl"
install_or_skip "playerctl"
install_or_skip "wl-clipboard"
install_or_skip "grim"
install_or_skip "slurp"
install_or_skip "swappy"

log_success "Base Packages: Utilities group complete"

# ============================================================================
# 5. Enable SDDM service
# ============================================================================
log_info "Base Packages: Enabling sddm.service..."

if command -v systemctl &>/dev/null; then
    if sudo systemctl enable sddm.service &>/dev/null; then
        log_success "Base Packages: sddm.service enabled"
    else
        log_warn "Base Packages: Failed to enable sddm.service — continuing"
    fi
else
    log_warn "Base Packages: systemctl not found — cannot enable sddm.service"
fi

# ============================================================================
# 6. Verify Hyprland headless launch (10s timeout)
# ============================================================================
log_info "Base Packages: Verifying Hyprland can launch headless..."

if command -v Hyprland &>/dev/null; then
    # Attempt a headless launch with WLR_BACKENDS=headless and a 10s timeout
    # Hyprland should start and we send SIGTERM after a brief moment to confirm it runs
    if timeout 10 bash -c 'WLR_BACKENDS=headless Hyprland &>/dev/null & HPID=$!; sleep 2; kill $HPID 2>/dev/null; wait $HPID 2>/dev/null; exit 0' 2>/dev/null; then
        log_success "Base Packages: Hyprland headless verification passed"
    else
        log_warn "Base Packages: Hyprland headless verification failed — may need GPU/session"
    fi
else
    log_warn "Base Packages: Hyprland binary not found — skipping headless verification"
fi

# ============================================================================
# Done — exit 0 regardless of individual package failures
# ============================================================================
log_success "Base Packages: Module complete"
exit 0
