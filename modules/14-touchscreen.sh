#!/bin/bash
#
# Hypr-Setup — Module 14: Touchscreen, Camera, and Video Calls
#
# Enables multi-touch gestures, on-screen keyboard, and video call support:
#   1. Hyprgrass — multi-touch gestures (pinch-to-zoom, three-finger swipe)
#   2. wvkbd — on-screen keyboard themed to active theme
#   3. wvkbd auto-show/hide — focus → 500ms show, physical key → 300ms hide
#   4. v4l2-loopback — virtual camera device creation
#   5. cameractrls — webcam parameter adjustment
#   6. xdg-desktop-portal-hyprland — PipeWire-based screen sharing
#
# Hardware-conditional:
#   - Touchscreen absent → skip Hyprgrass + wvkbd (log info)
#   - Camera absent → skip v4l2-loopback + cameractrls (log info)
#   - xdg-desktop-portal-hyprland always installed (needed regardless)
#
# Uses install_or_skip for continue-on-failure pattern.
# Exit 0 even if individual packages/configs fail.
#
# Requirements: 14.1, 14.2, 14.3, 14.4, 14.5, 14.6, 14.7
#

# ============================================================================
# 0. Hardware Detection
# ============================================================================
HAS_TOUCHSCREEN="$(state_get "hardware.has_touchscreen")"
HAS_CAMERA="$(state_get "hardware.has_camera")"

log_info "Touchscreen: Hardware detection — touchscreen=${HAS_TOUCHSCREEN}, camera=${HAS_CAMERA}"

# ============================================================================
# 1. Hyprgrass — Multi-touch gestures (pinch-to-zoom, three-finger swipe)
# ============================================================================
if [[ "${HAS_TOUCHSCREEN}" == "true" ]]; then
    log_info "Touchscreen: Installing Hyprgrass for multi-touch gestures..."

    install_or_skip "hyprgrass"

    # Configure Hyprgrass in Hyprland plugin config
    HYPR_TOUCH_CONF="${HOME}/.config/hypr/touchscreen.conf"
    mkdir -p "${HOME}/.config/hypr" 2>/dev/null

    log_info "Touchscreen: Configuring Hyprgrass gestures..."
    cat > "${HYPR_TOUCH_CONF}" <<'EOF'
# Hyprgrass — Multi-touch gesture configuration
# Requirement 14.1: pinch-to-zoom, three-finger swipe for workspace switching

plugin {
    touch_gestures {
        # Sensitivity (higher = less sensitive)
        sensitivity = 4.0

        # Workspace swipe (three-finger horizontal)
        workspace_swipe_fingers = 3
        workspace_swipe_distance = 300
        workspace_swipe_cancel_ratio = 0.3

        # Long press for context menu
        long_press_delay = 400

        # Edge swipe for toggling special workspaces
        edge_margin = 50

        # Experimental features
        experimental {
            # Pinch-to-zoom gesture for supported applications
            send_cancel = 1
        }
    }
}

# Three-finger swipe gestures (workspace switching)
gestures {
    workspace_swipe = true
    workspace_swipe_fingers = 3
    workspace_swipe_distance = 300
    workspace_swipe_cancel_ratio = 0.3
    workspace_swipe_min_speed_to_force = 30
    workspace_swipe_create_new = true
}
EOF

    if [[ $? -eq 0 ]]; then
        log_success "Touchscreen: Hyprgrass gesture config written to ${HYPR_TOUCH_CONF}"
    else
        log_warn "Touchscreen: Failed to write Hyprgrass config — continuing"
    fi

    # Source touchscreen.conf from main hyprland.conf if not already
    HYPR_MAIN_CONF="${HOME}/.config/hypr/hyprland.conf"
    if [[ -f "${HYPR_MAIN_CONF}" ]]; then
        if ! grep -q "touchscreen.conf" "${HYPR_MAIN_CONF}" 2>/dev/null; then
            echo "source = ~/.config/hypr/touchscreen.conf" >> "${HYPR_MAIN_CONF}"
            log_info "Touchscreen: Added touchscreen.conf source to hyprland.conf"
        fi
    fi

    log_success "Touchscreen: Hyprgrass installation and configuration complete"
else
    log_info "Touchscreen: No touchscreen detected — skipping Hyprgrass configuration"
fi

# ============================================================================
# 2. wvkbd — On-screen keyboard themed to active theme
# ============================================================================
if [[ "${HAS_TOUCHSCREEN}" == "true" ]]; then
    log_info "Touchscreen: Installing wvkbd on-screen keyboard..."

    install_or_skip "wvkbd"

    # Determine active theme colors for wvkbd theming
    THEME_CONF="${HOME}/.config/hypr-setup/theme.toml"
    WVKBD_BG="#1e1e2e"
    WVKBD_FG="#cdd6f4"
    WVKBD_ACCENT="#89b4fa"

    if [[ -f "${THEME_CONF}" ]] && command -v tomlq &>/dev/null; then
        WVKBD_BG="$(tomlq -r '.colors.background // "#1e1e2e"' "${THEME_CONF}" 2>/dev/null)" || WVKBD_BG="#1e1e2e"
        WVKBD_FG="$(tomlq -r '.colors.foreground // "#cdd6f4"' "${THEME_CONF}" 2>/dev/null)" || WVKBD_FG="#cdd6f4"
        WVKBD_ACCENT="$(tomlq -r '.colors.accent // "#89b4fa"' "${THEME_CONF}" 2>/dev/null)" || WVKBD_ACCENT="#89b4fa"
    fi

    # Write wvkbd launch script with theme colors
    WVKBD_LAUNCHER="${HOME}/.local/bin/wvkbd-launch.sh"
    mkdir -p "${HOME}/.local/bin" 2>/dev/null

    cat > "${WVKBD_LAUNCHER}" <<EOF
#!/bin/bash
# wvkbd launcher with active theme colors
# Requirement 14.2: On-screen keyboard themed to active theme

exec wvkbd-mobintl \\
    --bg "${WVKBD_BG}" \\
    --fg "${WVKBD_FG}" \\
    --fg-sp "${WVKBD_ACCENT}" \\
    --press "${WVKBD_ACCENT}" \\
    --press-sp "${WVKBD_FG}" \\
    --landscape-layers full,special,emoji \\
    --hidden
EOF
    chmod +x "${WVKBD_LAUNCHER}"

    if [[ $? -eq 0 ]]; then
        log_success "Touchscreen: wvkbd launcher created at ${WVKBD_LAUNCHER}"
    else
        log_warn "Touchscreen: Failed to create wvkbd launcher — continuing"
    fi

    log_success "Touchscreen: wvkbd installation complete"
else
    log_info "Touchscreen: No touchscreen detected — skipping wvkbd configuration"
fi

# ============================================================================
# 3. wvkbd auto-show/hide (focus → 500ms show, physical key → 300ms hide)
# ============================================================================
if [[ "${HAS_TOUCHSCREEN}" == "true" ]]; then
    log_info "Touchscreen: Configuring wvkbd auto-show/hide daemon..."

    # Create auto-show/hide script that monitors focus events
    WVKBD_AUTOTOGGLE="${HOME}/.local/bin/wvkbd-autotoggle.sh"

    cat > "${WVKBD_AUTOTOGGLE}" <<'EOF'
#!/bin/bash
# wvkbd auto-show/hide daemon
# Requirement 14.3:
#   - Text input focus → show keyboard after 500ms
#   - Physical key press → hide keyboard after 300ms
#
# Uses hyprctl to monitor active window and input events.

SHOW_DELAY_MS=500
HIDE_DELAY_MS=300
KEYBOARD_VISIBLE=false
HIDE_PID=""
SHOW_PID=""

show_keyboard() {
    # Cancel any pending hide
    [[ -n "${HIDE_PID}" ]] && kill "${HIDE_PID}" 2>/dev/null
    HIDE_PID=""

    if [[ "${KEYBOARD_VISIBLE}" != "true" ]]; then
        SHOW_PID=$( (sleep "$(echo "scale=3; ${SHOW_DELAY_MS}/1000" | bc)" && pkill -USR2 wvkbd-mobintl 2>/dev/null) & echo $!)
        KEYBOARD_VISIBLE=true
    fi
}

hide_keyboard() {
    # Cancel any pending show
    [[ -n "${SHOW_PID}" ]] && kill "${SHOW_PID}" 2>/dev/null
    SHOW_PID=""

    if [[ "${KEYBOARD_VISIBLE}" == "true" ]]; then
        HIDE_PID=$( (sleep "$(echo "scale=3; ${HIDE_DELAY_MS}/1000" | bc)" && pkill -USR1 wvkbd-mobintl 2>/dev/null) & echo $!)
        KEYBOARD_VISIBLE=false
    fi
}

# Monitor Hyprland events for focus changes and keyboard input
socat -u "UNIX-CONNECT:/tmp/hypr/${HYPRLAND_INSTANCE_SIGNATURE}/.socket2.sock" - 2>/dev/null | while IFS= read -r line; do
    case "${line}" in
        activewindow\>*|focusedmon\>*)
            # Check if focused window is a text input (heuristic)
            ACTIVE_CLASS="$(hyprctl activewindow -j 2>/dev/null | jq -r '.class // ""')"
            case "${ACTIVE_CLASS}" in
                *terminal*|*Term*|*code*|*Code*|*editor*|*Editor*|*obsidian*|*firefox*|*zen*|*chromium*)
                    show_keyboard
                    ;;
            esac
            ;;
        keyboard\>*)
            # Physical keyboard activity detected — hide virtual keyboard
            hide_keyboard
            ;;
    esac
done
EOF
    chmod +x "${WVKBD_AUTOTOGGLE}"

    if [[ $? -eq 0 ]]; then
        log_success "Touchscreen: wvkbd auto-toggle script created at ${WVKBD_AUTOTOGGLE}"
    else
        log_warn "Touchscreen: Failed to create wvkbd auto-toggle script — continuing"
    fi

    # Create systemd user service for wvkbd + autotoggle
    SYSTEMD_USER_DIR="${HOME}/.config/systemd/user"
    mkdir -p "${SYSTEMD_USER_DIR}" 2>/dev/null

    # wvkbd service
    cat > "${SYSTEMD_USER_DIR}/wvkbd.service" <<EOF
[Unit]
Description=wvkbd on-screen keyboard
After=hyprland-session.target
PartOf=hyprland-session.target

[Service]
Type=simple
ExecStart=${HOME}/.local/bin/wvkbd-launch.sh
Restart=on-failure
RestartSec=3

[Install]
WantedBy=hyprland-session.target
EOF

    # wvkbd-autotoggle service
    cat > "${SYSTEMD_USER_DIR}/wvkbd-autotoggle.service" <<EOF
[Unit]
Description=wvkbd auto-show/hide daemon
After=wvkbd.service
Requires=wvkbd.service

[Service]
Type=simple
ExecStart=${HOME}/.local/bin/wvkbd-autotoggle.sh
Restart=on-failure
RestartSec=3

[Install]
WantedBy=hyprland-session.target
EOF

    # Enable user services (will activate on next login)
    systemctl --user enable wvkbd.service &>/dev/null
    systemctl --user enable wvkbd-autotoggle.service &>/dev/null

    log_success "Touchscreen: wvkbd auto-show/hide configured (show=500ms, hide=300ms)"
else
    log_info "Touchscreen: No touchscreen detected — skipping wvkbd auto-toggle"
fi

# ============================================================================
# 4. v4l2-loopback and cameractrls — Virtual camera and webcam controls
# ============================================================================
if [[ "${HAS_CAMERA}" == "true" ]]; then
    log_info "Touchscreen: Installing v4l2-loopback and cameractrls..."

    install_or_skip "v4l2-loopback-dkms"
    install_or_skip "v4l2-loopback-utils"
    install_or_skip "cameractrls"

    # Configure v4l2-loopback module parameters
    V4L2_CONF="/etc/modprobe.d/v4l2-loopback.conf"
    log_info "Touchscreen: Configuring v4l2-loopback module..."

    sudo tee "${V4L2_CONF}" >/dev/null <<'EOF'
# v4l2-loopback — Virtual camera device for screen sharing / video calls
# Creates one virtual camera device (/dev/video10)
options v4l2-loopback devices=1 video_nr=10 card_label="Virtual Camera" exclusive_caps=1
EOF

    if [[ $? -eq 0 ]]; then
        log_success "Touchscreen: v4l2-loopback module configured"
    else
        log_warn "Touchscreen: Failed to write v4l2-loopback config — continuing"
    fi

    # Load module on boot
    V4L2_LOAD="/etc/modules-load.d/v4l2-loopback.conf"
    echo "v4l2-loopback" | sudo tee "${V4L2_LOAD}" >/dev/null

    # Configure cameractrls defaults (brightness, contrast, white balance)
    CAMERACTRLS_CONF="${HOME}/.config/cameractrls/settings.json"
    mkdir -p "${HOME}/.config/cameractrls" 2>/dev/null

    cat > "${CAMERACTRLS_CONF}" <<'EOF'
{
    "version": 1,
    "defaults": {
        "brightness": 128,
        "contrast": 32,
        "white_balance_automatic": true,
        "auto_exposure": true
    }
}
EOF

    if [[ $? -eq 0 ]]; then
        log_success "Touchscreen: cameractrls defaults configured"
    else
        log_warn "Touchscreen: Failed to write cameractrls config — continuing"
    fi

    log_success "Touchscreen: v4l2-loopback and cameractrls installation complete"
else
    log_info "Touchscreen: No camera detected — skipping v4l2-loopback and cameractrls configuration"
fi

# ============================================================================
# 5. xdg-desktop-portal-hyprland — Screen sharing (always installed)
# ============================================================================
log_info "Touchscreen: Installing xdg-desktop-portal-hyprland for screen sharing..."

install_or_skip "xdg-desktop-portal-hyprland"
install_or_skip "xdg-desktop-portal"
install_or_skip "pipewire"
install_or_skip "wireplumber"

# Ensure portal config directory exists and set preferred portal
XDP_CONF_DIR="${HOME}/.config/xdg-desktop-portal"
mkdir -p "${XDP_CONF_DIR}" 2>/dev/null

cat > "${XDP_CONF_DIR}/hyprland-portals.conf" <<'EOF'
[preferred]
default=hyprland;gtk
org.freedesktop.impl.portal.FileChooser=gtk
org.freedesktop.impl.portal.ScreenCast=hyprland
org.freedesktop.impl.portal.Screenshot=hyprland
EOF

if [[ $? -eq 0 ]]; then
    log_success "Touchscreen: xdg-desktop-portal-hyprland configured for screen sharing"
else
    log_warn "Touchscreen: Failed to write portal config — continuing"
fi

log_success "Touchscreen: Screen sharing portal installation complete"

# ============================================================================
# Done — exit 0 regardless of individual failures (continue-on-failure)
# ============================================================================
log_success "Touchscreen: Module 14 complete"
exit 0
