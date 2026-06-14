#!/bin/bash
#
# Hypr-Setup — Module 12: Notification Center
#
# Installs and configures SwayNC notification center:
#   1. Install SwayNC (swaync) package
#   2. Deploy config/swaync/config.json (rounded corners, blur, grouping, 5s auto-dismiss, 300ms animation)
#   3. Deploy config/swaync/style.css (themed via {{placeholders}} for active theme)
#   4. Control center panel: WiFi, BT, brightness, volume, night light, DND, theme, power
#   5. Notification actions: reply, dismiss, expand
#   6. DND mode: suppress alerts, queue for history
#   7. 24h notification history (max 100 entries)
#
# Requirements: 12.1, 12.2, 12.3, 12.4, 12.5, 12.6, 12.7
#

# Resolve project root relative to this module
MODULE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${MODULE_DIR}/.." && pwd)"

# --- Configuration paths ---
SWAYNC_CONFIG_SRC="${PROJECT_ROOT}/config/swaync"
SWAYNC_CONFIG_DEST="${HOME}/.config/swaync"

# --- 1. Install SwayNC ---
log_info "Notifications: Installing SwayNC..."

install_or_skip "swaync"

# --- 2. Deploy SwayNC configuration files ---
log_info "Notifications: Deploying configuration to ${SWAYNC_CONFIG_DEST}/"

mkdir -p "${SWAYNC_CONFIG_DEST}"

config_files=(
    "config.json"
    "style.css"
)

deploy_failures=0

for conf_file in "${config_files[@]}"; do
    src="${SWAYNC_CONFIG_SRC}/${conf_file}"
    dest="${SWAYNC_CONFIG_DEST}/${conf_file}"

    if [[ ! -f "${src}" ]]; then
        log_warn "Notifications: Source file missing — ${src}"
        ((deploy_failures++))
        continue
    fi

    if cp "${src}" "${dest}"; then
        log_success "Notifications: Deployed ${conf_file}"
    else
        log_error "Notifications: Failed to deploy ${conf_file}"
        ((deploy_failures++))
    fi
done

if [[ ${deploy_failures} -eq 0 ]]; then
    log_success "Notifications: All configuration files deployed successfully"
else
    log_warn "Notifications: ${deploy_failures} file(s) failed to deploy"
fi

# --- 3. Verify configuration ---
# Confirm config.json meets requirements:
#   - Rounded corners (12px): handled in style.css via border-radius
#   - Background blur: handled in style.css via backdrop-filter
#   - Grouping by application: SwayNC groups by default with notification-visibility
#   - 5s auto-dismiss: timeout=5 in config.json
#   - 300ms animation: transition-time=300 in config.json
#   - Control center panel: buttons-grid widget with WiFi, BT, brightness, volume,
#     night light, DND, theme, power toggles
#   - Notification actions (reply, dismiss, expand): hide-on-action + inline reply in style.css
#   - DND mode: widget-dnd configured, swaync-client -d toggle
#   - 24h history (max 100): notification-max-age=86400, notification-history-max=100

log_info "Notifications: Verifying deployed config.json..."

if [[ -f "${SWAYNC_CONFIG_DEST}/config.json" ]]; then
    # Quick sanity check on key settings
    if command -v jq &>/dev/null; then
        timeout_val=$(jq -r '.timeout // empty' "${SWAYNC_CONFIG_DEST}/config.json" 2>/dev/null)
        transition_val=$(jq -r '.["transition-time"] // empty' "${SWAYNC_CONFIG_DEST}/config.json" 2>/dev/null)
        history_max=$(jq -r '.["widget-config"].notifications["notification-history-max"] // empty' "${SWAYNC_CONFIG_DEST}/config.json" 2>/dev/null)
        max_age=$(jq -r '.["widget-config"].notifications["notification-max-age"] // empty' "${SWAYNC_CONFIG_DEST}/config.json" 2>/dev/null)

        if [[ "${timeout_val}" == "5" ]]; then
            log_success "Notifications: Auto-dismiss timeout = 5s ✓"
        else
            log_warn "Notifications: Unexpected timeout value: ${timeout_val}"
        fi

        if [[ "${transition_val}" == "300" ]]; then
            log_success "Notifications: Animation transition = 300ms ✓"
        else
            log_warn "Notifications: Unexpected transition-time value: ${transition_val}"
        fi

        if [[ "${history_max}" == "100" ]]; then
            log_success "Notifications: History max = 100 entries ✓"
        else
            log_warn "Notifications: Unexpected notification-history-max: ${history_max}"
        fi

        if [[ "${max_age}" == "86400" ]]; then
            log_success "Notifications: History retention = 24h (86400s) ✓"
        else
            log_warn "Notifications: Unexpected notification-max-age: ${max_age}"
        fi
    else
        log_info "Notifications: jq not available — skipping config verification"
    fi
else
    log_warn "Notifications: config.json not found at destination after deploy"
fi

# --- 4. Reload SwayNC if running ---
if command -v swaync-client &>/dev/null; then
    log_info "Notifications: Reloading SwayNC configuration..."
    if swaync-client -rs 2>/dev/null; then
        log_success "Notifications: SwayNC reloaded with new configuration"
    else
        log_info "Notifications: SwayNC not currently running — config will apply on next start"
    fi
else
    log_info "Notifications: swaync-client not available — config will apply on next launch"
fi

log_success "Notifications: Module completed"
exit 0
