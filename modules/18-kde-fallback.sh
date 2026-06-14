#!/bin/bash
#
# Hypr-Setup — Module 18: KDE Plasma 6 Fallback Desktop
#
# Installs KDE Plasma 6 as a fallback desktop session:
#   1. Install KDE Plasma 6 desktop environment (plasma-desktop meta package)
#   2. Register Plasma session entry in SDDM session menu
#   3. Configure SDDM to list all installed session types
#
# SDDM auto-detects sessions from:
#   /usr/share/wayland-sessions/ (Wayland sessions)
#   /usr/share/xsessions/        (X11 sessions)
#
# Requirements: 21.1, 21.3
#

# Resolve project root relative to this module
MODULE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${MODULE_DIR}/.." && pwd)"

# --- 1. Install KDE Plasma 6 desktop environment ---
log_info "KDE Fallback: Installing KDE Plasma 6 desktop environment..."

# Install plasma-desktop (core Plasma 6 session) and essential components
install_or_skip "plasma-desktop"
install_or_skip "plasma-workspace"
install_or_skip "kde-cli-tools"
install_or_skip "kscreen"
install_or_skip "powerdevil"
install_or_skip "systemsettings"

# --- 2. Register Plasma session in SDDM ---
log_info "KDE Fallback: Verifying Plasma session file is registered..."

# Plasma installs session files automatically. Verify they exist.
WAYLAND_SESSION="/usr/share/wayland-sessions/plasma.desktop"
X11_SESSION="/usr/share/xsessions/plasmax11.desktop"

session_found=false

if [[ -f "${WAYLAND_SESSION}" ]]; then
    log_success "KDE Fallback: Plasma Wayland session registered — ${WAYLAND_SESSION}"
    session_found=true
fi

if [[ -f "${X11_SESSION}" ]]; then
    log_success "KDE Fallback: Plasma X11 session registered — ${X11_SESSION}"
    session_found=true
fi

# Also check alternative session file names (varies across distros/versions)
ALT_WAYLAND="/usr/share/wayland-sessions/plasmawayland.desktop"
ALT_X11="/usr/share/xsessions/plasma.desktop"

if [[ -f "${ALT_WAYLAND}" ]]; then
    log_success "KDE Fallback: Plasma Wayland session registered — ${ALT_WAYLAND}"
    session_found=true
fi

if [[ -f "${ALT_X11}" ]]; then
    log_success "KDE Fallback: Plasma X11 session registered — ${ALT_X11}"
    session_found=true
fi

if [[ "${session_found}" == "false" ]]; then
    log_warn "KDE Fallback: No Plasma session file found — SDDM may not list Plasma session"
    log_warn "KDE Fallback: Expected at: ${WAYLAND_SESSION} or ${X11_SESSION}"
fi

# --- 3. Configure SDDM to list all sessions ---
log_info "KDE Fallback: Configuring SDDM to list all installed sessions..."

SDDM_CONF_DIR="/etc/sddm.conf.d"
SDDM_CONF="${SDDM_CONF_DIR}/10-sessions.conf"

# SDDM auto-detects sessions from wayland-sessions/ and xsessions/ directories.
# We ensure the configuration explicitly points to both directories so all
# installed sessions (Hyprland, Plasma, etc.) appear in the session menu.

if sudo mkdir -p "${SDDM_CONF_DIR}" 2>/dev/null; then
    sudo tee "${SDDM_CONF}" > /dev/null 2>&1 <<EOF
# Hypr-Setup: SDDM session discovery configuration
# Ensures all installed desktop sessions are listed in the login screen menu.

[General]
# Display both Wayland and X11 sessions
DisplayServer=wayland

[Wayland]
SessionDir=/usr/share/wayland-sessions

[X11]
SessionDir=/usr/share/xsessions
EOF

    if [[ $? -eq 0 ]]; then
        log_success "KDE Fallback: SDDM session configuration deployed — ${SDDM_CONF}"
    else
        log_warn "KDE Fallback: Failed to write SDDM session configuration"
    fi
else
    log_warn "KDE Fallback: Failed to create SDDM config directory — ${SDDM_CONF_DIR}"
fi

# --- 4. Verify SDDM will list all sessions ---
log_info "KDE Fallback: Verifying session listing..."

wayland_sessions=()
x11_sessions=()

if [[ -d "/usr/share/wayland-sessions" ]]; then
    while IFS= read -r -d '' session; do
        session_name=$(basename "${session}" .desktop)
        wayland_sessions+=("${session_name}")
    done < <(find /usr/share/wayland-sessions -name "*.desktop" -print0 2>/dev/null)
fi

if [[ -d "/usr/share/xsessions" ]]; then
    while IFS= read -r -d '' session; do
        session_name=$(basename "${session}" .desktop)
        x11_sessions+=("${session_name}")
    done < <(find /usr/share/xsessions -name "*.desktop" -print0 2>/dev/null)
fi

total_sessions=$(( ${#wayland_sessions[@]} + ${#x11_sessions[@]} ))

if [[ ${total_sessions} -gt 0 ]]; then
    log_success "KDE Fallback: ${total_sessions} session(s) available for SDDM"
    for s in "${wayland_sessions[@]}"; do
        log_info "KDE Fallback:   [Wayland] ${s}"
    done
    for s in "${x11_sessions[@]}"; do
        log_info "KDE Fallback:   [X11] ${s}"
    done
else
    log_warn "KDE Fallback: No session files found — SDDM session menu may be empty"
fi

log_success "KDE Fallback: Module completed"
exit 0
