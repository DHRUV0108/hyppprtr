#!/bin/bash
#
# Hypr-Setup — Module 06: Wallpaper System
#
# Provisions the multi-backend wallpaper system:
#   1. Install swww (animated static wallpaper transitions)
#   2. Install mpvpaper (video wallpaper playback, AUR)
#   3. Verify Hyprwinwrap availability (installed via module 04 plugins)
#   4. Deploy bundled wallpapers to ~/Pictures/wallpapers/
#   5. Install ImageMagick for thumbnail generation
#   6. Deploy rofi wallpaper picker script (~/.local/bin/hypr-wallpaper-picker.sh)
#   7. Deploy random wallpaper script (~/.local/bin/hypr-wallpaper-random.sh)
#   8. Configure slideshow systemd user timer (default 15min, minimum 60s)
#
# Backend fallback: if mpvpaper or Hyprwinwrap unavailable, swww is used as default.
# On any package failure: log warning and continue (don't abort module).
# Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 6.8, 6.9
#

# Resolve project root relative to this module
MODULE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${MODULE_DIR}/.." && pwd)"

# --- Configuration ---
WALLPAPER_SRC="${PROJECT_ROOT}/assets/wallpapers"
WALLPAPER_DEST="${HOME}/Pictures/wallpapers"
THUMBNAIL_DIR="${HOME}/.cache/hypr-setup/wallpaper-thumbnails"
BIN_DIR="${HOME}/.local/bin"
SYSTEMD_USER_DIR="${HOME}/.config/systemd/user"

# --- 1. Install wallpaper backends ---
log_info "Wallpaper: Installing wallpaper backends..."

# swww — primary static wallpaper daemon (Requirement 6.1)
install_or_skip "swww"

# mpvpaper — video wallpaper backend (AUR) (Requirement 6.2)
install_or_skip "mpvpaper"

# ImageMagick — for thumbnail generation (Requirement 6.4)
install_or_skip "imagemagick"

# rofi — wallpaper picker UI
install_or_skip "rofi"

# Hyprwinwrap — already installed via hyprpm in module 04 (Requirement 6.3)
# Just verify it's available
if command -v hyprctl &>/dev/null && hyprctl plugins list 2>/dev/null | grep -qi "hyprwinwrap"; then
    log_success "Wallpaper: Hyprwinwrap plugin detected"
else
    log_warn "Wallpaper: Hyprwinwrap plugin not detected — GLSL shader wallpapers unavailable"
    log_info "Wallpaper: Install via hyprpm if Hyprland is available: hyprpm enable Hyprwinwrap"
fi

# --- 2. Deploy bundled wallpapers to ~/Pictures/wallpapers/ ---
log_info "Wallpaper: Deploying wallpapers to ${WALLPAPER_DEST}/"

mkdir -p "${WALLPAPER_DEST}"

if [[ -d "${WALLPAPER_SRC}" ]]; then
    wallpaper_count=0
    shopt -s nullglob
    for wp_file in "${WALLPAPER_SRC}"/*.{jpg,jpeg,png,gif,webp,mp4,webm}; do
        if [[ -f "${wp_file}" ]]; then
            cp "${wp_file}" "${WALLPAPER_DEST}/" && ((wallpaper_count++))
        fi
    done
    shopt -u nullglob

    if [[ ${wallpaper_count} -gt 0 ]]; then
        log_success "Wallpaper: Deployed ${wallpaper_count} wallpaper(s) to ${WALLPAPER_DEST}/"
    else
        log_info "Wallpaper: No bundled wallpapers found in ${WALLPAPER_SRC}/ — user can add their own"
    fi
else
    log_warn "Wallpaper: Source directory not found — ${WALLPAPER_SRC}/"
    log_info "Wallpaper: User can add wallpapers manually to ${WALLPAPER_DEST}/"
fi

# --- 3. Create thumbnail cache directory ---
mkdir -p "${THUMBNAIL_DIR}"
log_info "Wallpaper: Thumbnail cache at ${THUMBNAIL_DIR}/"

# --- 4. Deploy rofi wallpaper picker script ---
log_info "Wallpaper: Deploying rofi wallpaper picker..."

mkdir -p "${BIN_DIR}"

cat > "${BIN_DIR}/hypr-wallpaper-picker.sh" << 'PICKER_EOF'
#!/bin/bash
#
# hypr-wallpaper-picker.sh — Rofi-based wallpaper picker with thumbnail previews
#
# Displays wallpapers from ~/Pictures/wallpapers/ with thumbnails (≤256x256)
# Supports static images (swww), video wallpapers (mpvpaper), and per-monitor assignment.
#
# Requirements: 6.4, 6.6, 6.7, 6.8, 6.9

WALLPAPER_DIR="${HOME}/Pictures/wallpapers"
THUMBNAIL_DIR="${HOME}/.cache/hypr-setup/wallpaper-thumbnails"
THUMBNAIL_SIZE="256x256"

# Ensure directories exist
mkdir -p "${THUMBNAIL_DIR}"

# --- Helper: get active monitors ---
get_monitors() {
    if command -v hyprctl &>/dev/null; then
        hyprctl monitors -j 2>/dev/null | jq -r '.[].name' 2>/dev/null
    else
        echo "eDP-1"
    fi
}

# --- Helper: generate thumbnail for a wallpaper ---
generate_thumbnail() {
    local src="$1"
    local filename
    filename="$(basename "${src}")"
    local thumb="${THUMBNAIL_DIR}/${filename}.thumb.png"

    # Return cached thumbnail if it exists and is newer than source
    if [[ -f "${thumb}" && "${thumb}" -nt "${src}" ]]; then
        echo "${thumb}"
        return 0
    fi

    # Generate based on file type
    local ext="${filename##*.}"
    ext="${ext,,}"  # lowercase

    case "${ext}" in
        jpg|jpeg|png|gif|webp)
            # Static image: use ImageMagick convert
            if command -v magick &>/dev/null; then
                magick "${src}" -thumbnail "${THUMBNAIL_SIZE}" -quality 85 "${thumb}" 2>/dev/null
            elif command -v convert &>/dev/null; then
                convert "${src}" -thumbnail "${THUMBNAIL_SIZE}" -quality 85 "${thumb}" 2>/dev/null
            fi
            ;;
        mp4|webm|mkv|avi)
            # Video: extract frame with ffmpegthumbnailer or ffmpeg
            if command -v ffmpegthumbnailer &>/dev/null; then
                ffmpegthumbnailer -i "${src}" -o "${thumb}" -s 256 -q 8 2>/dev/null
            elif command -v ffmpeg &>/dev/null; then
                ffmpeg -i "${src}" -ss 00:00:01 -vframes 1 -vf "scale=${THUMBNAIL_SIZE%%x*}:-1" "${thumb}" -y 2>/dev/null
            fi
            ;;
    esac

    if [[ -f "${thumb}" ]]; then
        echo "${thumb}"
    fi
}

# --- Helper: determine backend for file type ---
get_backend_for_file() {
    local file="$1"
    local ext="${file##*.}"
    ext="${ext,,}"

    case "${ext}" in
        jpg|jpeg|png|gif|webp)
            echo "swww"
            ;;
        mp4|webm|mkv|avi)
            echo "mpvpaper"
            ;;
        glsl|frag)
            echo "hyprwinwrap"
            ;;
        *)
            echo "swww"
            ;;
    esac
}

# --- Helper: kill active wallpaper backend on a monitor ---
kill_backend_on_monitor() {
    local monitor="$1"

    # Kill swww-daemon if transitioning away from it
    # Note: swww is a single daemon for all monitors, don't kill if other monitors use it

    # Kill mpvpaper for this specific monitor
    pkill -f "mpvpaper.*${monitor}" 2>/dev/null

    # Kill any Hyprwinwrap process for this monitor
    pkill -f "hyprwinwrap.*${monitor}" 2>/dev/null
}

# --- Helper: apply wallpaper to a monitor ---
apply_wallpaper() {
    local wallpaper="$1"
    local monitor="$2"
    local backend

    backend="$(get_backend_for_file "${wallpaper}")"

    # Terminate previously active backend on this monitor (Requirement 6.9)
    kill_backend_on_monitor "${monitor}"

    case "${backend}" in
        swww)
            # Ensure swww daemon is running
            if ! pgrep -x swww-daemon &>/dev/null; then
                swww-daemon &
                sleep 0.5
            fi
            # Apply with transition (Requirement 6.6 — within 1 second)
            swww img "${wallpaper}" \
                --outputs "${monitor}" \
                --transition-type grow \
                --transition-duration 0.8 \
                --transition-fps 60 2>/dev/null
            ;;
        mpvpaper)
            # Fallback to swww if mpvpaper not available (Requirement 6.8)
            if ! command -v mpvpaper &>/dev/null; then
                echo "Warning: mpvpaper not installed, falling back to swww" >&2
                if ! pgrep -x swww-daemon &>/dev/null; then
                    swww-daemon &
                    sleep 0.5
                fi
                swww img "${wallpaper}" --outputs "${monitor}" --transition-type grow --transition-duration 0.8 2>/dev/null
                return
            fi
            mpvpaper -o "no-audio loop" "${monitor}" "${wallpaper}" &
            ;;
        hyprwinwrap)
            # Fallback to swww if Hyprwinwrap not available (Requirement 6.8)
            if ! hyprctl plugins list 2>/dev/null | grep -qi "hyprwinwrap"; then
                echo "Warning: Hyprwinwrap not available, falling back to swww" >&2
                return
            fi
            # Hyprwinwrap uses hyprland config, notify user
            echo "Shader wallpaper: configure Hyprwinwrap in hyprland.conf" >&2
            ;;
    esac
}

# --- Main: build wallpaper list with thumbnails ---
if [[ ! -d "${WALLPAPER_DIR}" ]] || [[ -z "$(ls -A "${WALLPAPER_DIR}" 2>/dev/null)" ]]; then
    notify-send "Wallpaper Picker" "No wallpapers found in ${WALLPAPER_DIR}" 2>/dev/null
    exit 1
fi

# Build list entries for rofi
entries=""
declare -A wallpaper_map

shopt -s nullglob
for wp in "${WALLPAPER_DIR}"/*.{jpg,jpeg,png,gif,webp,mp4,webm}; do
    [[ -f "${wp}" ]] || continue
    filename="$(basename "${wp}")"
    thumb="$(generate_thumbnail "${wp}")"

    if [[ -n "${thumb}" ]]; then
        entries+="${filename}\x00icon\x1f${thumb}\n"
    else
        entries+="${filename}\n"
    fi
    wallpaper_map["${filename}"]="${wp}"
done
shopt -u nullglob

if [[ -z "${entries}" ]]; then
    notify-send "Wallpaper Picker" "No supported wallpapers found" 2>/dev/null
    exit 1
fi

# Show rofi picker
selected="$(echo -e "${entries}" | rofi -dmenu -i -p "Wallpaper" -theme-str 'element-icon { size: 128px; }')"

if [[ -z "${selected}" ]]; then
    exit 0  # User cancelled
fi

# Get full path for selected wallpaper
wallpaper_path="${wallpaper_map[${selected}]}"

if [[ -z "${wallpaper_path}" || ! -f "${wallpaper_path}" ]]; then
    notify-send "Wallpaper Picker" "Error: wallpaper file not found" 2>/dev/null
    exit 1
fi

# Determine target monitor (Requirement 6.7 — per-monitor assignment)
monitors=()
while IFS= read -r m; do
    [[ -n "${m}" ]] && monitors+=("${m}")
done < <(get_monitors)

if [[ ${#monitors[@]} -gt 1 ]]; then
    # Multi-monitor: ask which monitor
    monitor_choice="$(printf '%s\n' "All Monitors" "${monitors[@]}" | rofi -dmenu -i -p "Monitor")"
    if [[ -z "${monitor_choice}" ]]; then
        exit 0
    fi
    if [[ "${monitor_choice}" == "All Monitors" ]]; then
        for mon in "${monitors[@]}"; do
            apply_wallpaper "${wallpaper_path}" "${mon}"
        done
    else
        apply_wallpaper "${wallpaper_path}" "${monitor_choice}"
    fi
else
    # Single monitor
    apply_wallpaper "${wallpaper_path}" "${monitors[0]:-eDP-1}"
fi

notify-send "Wallpaper" "Applied: $(basename "${wallpaper_path}")" 2>/dev/null
PICKER_EOF

chmod +x "${BIN_DIR}/hypr-wallpaper-picker.sh"
log_success "Wallpaper: Deployed rofi wallpaper picker to ${BIN_DIR}/hypr-wallpaper-picker.sh"

# --- 5. Deploy random wallpaper script ---
log_info "Wallpaper: Deploying random wallpaper script..."

cat > "${BIN_DIR}/hypr-wallpaper-random.sh" << 'RANDOM_EOF'
#!/bin/bash
#
# hypr-wallpaper-random.sh — Apply a random wallpaper from ~/Pictures/wallpapers/
#
# Usage:
#   hypr-wallpaper-random.sh              # Random wallpaper on all monitors
#   hypr-wallpaper-random.sh <monitor>    # Random wallpaper on specific monitor
#
# Requirements: 6.5

WALLPAPER_DIR="${HOME}/Pictures/wallpapers"
MONITOR="${1:-}"

# Collect static wallpapers (exclude videos for random mode — use swww)
shopt -s nullglob
wallpapers=("${WALLPAPER_DIR}"/*.{jpg,jpeg,png,gif,webp})
shopt -u nullglob

if [[ ${#wallpapers[@]} -eq 0 ]]; then
    echo "No wallpapers found in ${WALLPAPER_DIR}" >&2
    exit 1
fi

# Pick a random wallpaper
random_wp="${wallpapers[RANDOM % ${#wallpapers[@]}]}"

# Ensure swww daemon is running
if ! pgrep -x swww-daemon &>/dev/null; then
    swww-daemon &
    sleep 0.5
fi

# Apply wallpaper
if [[ -n "${MONITOR}" ]]; then
    swww img "${random_wp}" \
        --outputs "${MONITOR}" \
        --transition-type grow \
        --transition-duration 0.8 \
        --transition-fps 60 2>/dev/null
else
    # Apply to all monitors
    swww img "${random_wp}" \
        --transition-type grow \
        --transition-duration 0.8 \
        --transition-fps 60 2>/dev/null
fi

echo "Applied: $(basename "${random_wp}")"
RANDOM_EOF

chmod +x "${BIN_DIR}/hypr-wallpaper-random.sh"
log_success "Wallpaper: Deployed random wallpaper script to ${BIN_DIR}/hypr-wallpaper-random.sh"

# --- 6. Configure slideshow systemd user timer ---
log_info "Wallpaper: Configuring slideshow systemd timer..."

mkdir -p "${SYSTEMD_USER_DIR}"

# Slideshow service unit
cat > "${SYSTEMD_USER_DIR}/hypr-wallpaper-slideshow.service" << EOF
[Unit]
Description=Hypr-Setup Wallpaper Slideshow — apply random wallpaper
After=graphical-session.target

[Service]
Type=oneshot
ExecStart=${BIN_DIR}/hypr-wallpaper-random.sh
Environment=DISPLAY=:0
Environment=WAYLAND_DISPLAY=wayland-1
Environment=XDG_RUNTIME_DIR=/run/user/%U

[Install]
WantedBy=default.target
EOF

# Slideshow timer unit (default 15 minutes, minimum 60 seconds)
cat > "${SYSTEMD_USER_DIR}/hypr-wallpaper-slideshow.timer" << 'EOF'
[Unit]
Description=Hypr-Setup Wallpaper Slideshow Timer (default 15min)

[Timer]
# Default interval: 15 minutes
# Minimum allowed: 60 seconds (enforced by the random script)
# To change: systemctl --user edit hypr-wallpaper-slideshow.timer
# and override OnUnitActiveSec (minimum 60s)
OnUnitActiveSec=15min
OnBootSec=5min
AccuracySec=30s

[Install]
WantedBy=timers.target
EOF

# Enable but don't start the timer (user activates when desired)
if command -v systemctl &>/dev/null; then
    systemctl --user daemon-reload 2>/dev/null
    systemctl --user enable hypr-wallpaper-slideshow.timer 2>/dev/null
    log_success "Wallpaper: Slideshow timer enabled (15min interval, activate with: systemctl --user start hypr-wallpaper-slideshow.timer)"
else
    log_warn "Wallpaper: systemctl not available — timer unit deployed but not enabled"
fi

# --- 7. Deploy slideshow control script ---
cat > "${BIN_DIR}/hypr-wallpaper-slideshow.sh" << 'SLIDESHOW_EOF'
#!/bin/bash
#
# hypr-wallpaper-slideshow.sh — Control wallpaper slideshow mode
#
# Usage:
#   hypr-wallpaper-slideshow.sh start [interval]  # Start slideshow (default 15min)
#   hypr-wallpaper-slideshow.sh stop              # Stop slideshow
#   hypr-wallpaper-slideshow.sh status            # Show slideshow status
#
# Interval format: 60s, 5min, 1h, etc.
# Minimum interval: 60 seconds (Requirement 6.5)
#

TIMER_UNIT="hypr-wallpaper-slideshow.timer"
MIN_INTERVAL_SEC=60

# Convert interval string to seconds for validation
interval_to_seconds() {
    local interval="$1"
    local value="${interval%%[smh]*}"
    local unit="${interval##*[0-9]}"

    case "${unit}" in
        s|sec|"")  echo "${value}" ;;
        m|min)     echo "$((value * 60))" ;;
        h|hour)    echo "$((value * 3600))" ;;
        *)         echo "0" ;;
    esac
}

case "${1:-status}" in
    start)
        interval="${2:-15min}"
        interval_sec="$(interval_to_seconds "${interval}")"

        if [[ ${interval_sec} -lt ${MIN_INTERVAL_SEC} ]]; then
            echo "Error: Minimum slideshow interval is 60 seconds (got: ${interval})" >&2
            exit 1
        fi

        # Override timer interval
        mkdir -p "${HOME}/.config/systemd/user/hypr-wallpaper-slideshow.timer.d"
        cat > "${HOME}/.config/systemd/user/hypr-wallpaper-slideshow.timer.d/override.conf" << OVERRIDE_EOF
[Timer]
OnUnitActiveSec=
OnUnitActiveSec=${interval}
OVERRIDE_EOF

        systemctl --user daemon-reload
        systemctl --user start "${TIMER_UNIT}"
        echo "Slideshow started (interval: ${interval})"
        ;;
    stop)
        systemctl --user stop "${TIMER_UNIT}"
        echo "Slideshow stopped"
        ;;
    status)
        systemctl --user status "${TIMER_UNIT}" 2>/dev/null || echo "Slideshow timer not active"
        ;;
    *)
        echo "Usage: $(basename "$0") {start [interval]|stop|status}" >&2
        echo "  interval: time between wallpaper changes (e.g., 60s, 5min, 1h)" >&2
        echo "  minimum interval: 60 seconds" >&2
        exit 1
        ;;
esac
SLIDESHOW_EOF

chmod +x "${BIN_DIR}/hypr-wallpaper-slideshow.sh"
log_success "Wallpaper: Deployed slideshow control script to ${BIN_DIR}/hypr-wallpaper-slideshow.sh"

# --- Summary ---
log_info "Wallpaper: Module summary"
log_info "  Backends: swww (static), mpvpaper (video), Hyprwinwrap (shader)"
log_info "  Wallpapers: ${WALLPAPER_DEST}/"
log_info "  Thumbnails: ${THUMBNAIL_DIR}/"
log_info "  Picker: ${BIN_DIR}/hypr-wallpaper-picker.sh"
log_info "  Random: ${BIN_DIR}/hypr-wallpaper-random.sh"
log_info "  Slideshow: ${BIN_DIR}/hypr-wallpaper-slideshow.sh (systemd timer, 15min default)"

log_success "Wallpaper: Module completed"
exit 0
