#!/bin/bash
#
# Hypr-Setup — Module 04: Hyprland Configuration
#
# Deploys Hyprland configuration files and installs compositor plugins:
#   1. Deploy hyprland.conf (blur, rounded corners, shadows)
#   2. Deploy animations.conf (spring-based animations <300ms, 5 bezier curves)
#   3. Deploy keybindings.conf (SUPER modifier, 10 workspaces, tiling, plugin toggles)
#   4. Deploy windowrules.conf (floating dialogs, PiP, per-app opacity)
#   5. Deploy plugins.conf (plugin settings)
#   6. Install plugins via hyprpm (graceful failure handling)
#
# On plugin failure: log warning and continue (don't abort module)
# Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7
#

# Resolve project root relative to this module
MODULE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${MODULE_DIR}/.." && pwd)"

# --- Configuration paths ---
HYPR_CONFIG_SRC="${PROJECT_ROOT}/config/hyprland"
HYPR_CONFIG_DEST="${HOME}/.config/hypr"

# --- 1. Deploy Hyprland configuration files ---
log_info "Hyprland Config: Deploying configuration files to ${HYPR_CONFIG_DEST}/"

mkdir -p "${HYPR_CONFIG_DEST}"

config_files=(
    "hyprland.conf"
    "animations.conf"
    "keybindings.conf"
    "windowrules.conf"
    "plugins.conf"
)

deploy_failures=0

for conf_file in "${config_files[@]}"; do
    src="${HYPR_CONFIG_SRC}/${conf_file}"
    dest="${HYPR_CONFIG_DEST}/${conf_file}"

    if [[ ! -f "${src}" ]]; then
        log_warn "Hyprland Config: Source file missing — ${src}"
        ((deploy_failures++))
        continue
    fi

    if cp "${src}" "${dest}"; then
        log_success "Hyprland Config: Deployed ${conf_file}"
    else
        log_error "Hyprland Config: Failed to deploy ${conf_file}"
        ((deploy_failures++))
    fi
done

if [[ ${deploy_failures} -eq 0 ]]; then
    log_success "Hyprland Config: All configuration files deployed successfully"
else
    log_warn "Hyprland Config: ${deploy_failures} file(s) failed to deploy"
fi

# --- 2. Install Hyprland plugins via hyprpm ---
log_info "Hyprland Config: Installing plugins via hyprpm..."

# Verify hyprpm is available
if ! command -v hyprpm &>/dev/null; then
    log_warn "Hyprland Config: hyprpm not found — skipping plugin installation"
    log_info "Hyprland Config: Plugins can be installed manually after Hyprland is available"
    log_success "Hyprland Config: Module completed (configs deployed, plugins skipped)"
    exit 0
fi

# Update hyprpm plugin repository headers
log_info "Hyprland Config: Updating hyprpm headers..."
if ! hyprpm update 2>/dev/null; then
    log_warn "Hyprland Config: hyprpm update failed — attempting plugin installs anyway"
fi

# Plugin repositories
# Each entry: "plugin_name|repository_url"
declare -a PLUGINS=(
    "Hyprglass|https://github.com/hyprwm/hyprland-plugins"
    "Hyprtrails|https://github.com/hyprwm/hyprland-plugins"
    "Hyprspace|https://github.com/KZDKM/Hyprspace"
    "Hyprexpo|https://github.com/hyprwm/hyprland-plugins"
    "Hyprbars|https://github.com/hyprwm/hyprland-plugins"
    "hypr-dynamic-cursors|https://github.com/VirtCode/hypr-dynamic-cursors"
    "Hyprfocus|https://github.com/pyt0xic/hyprfocus"
    "Hyprwinwrap|https://github.com/hyprwm/hyprland-plugins"
)

plugins_installed=0
plugins_failed=0

# Track repos already added to avoid duplicate adds
declare -A added_repos

for plugin_entry in "${PLUGINS[@]}"; do
    plugin_name="${plugin_entry%%|*}"
    plugin_repo="${plugin_entry##*|}"

    log_info "Hyprland Config: Installing plugin — ${plugin_name}"

    # Only add the repo if we haven't already
    if [[ -z "${added_repos[${plugin_repo}]}" ]]; then
        if hyprpm add "${plugin_repo}" 2>/dev/null; then
            added_repos["${plugin_repo}"]=1
            log_success "Hyprland Config: Added repository — ${plugin_repo}"
        else
            # Repo might already be added from a previous run
            added_repos["${plugin_repo}"]=1
            log_info "Hyprland Config: Repository may already exist — ${plugin_repo}"
        fi
    fi

    # Enable the plugin
    if hyprpm enable "${plugin_name}" 2>/dev/null; then
        log_success "Hyprland Config: Plugin installed — ${plugin_name}"
        ((plugins_installed++))
    else
        log_warn "Hyprland Config: Plugin failed to load — ${plugin_name} (continuing)"
        ((plugins_failed++))
    fi
done

# --- 3. Summary ---
log_info "Hyprland Config: Plugin summary — ${plugins_installed} installed, ${plugins_failed} failed"

if [[ ${plugins_failed} -gt 0 ]]; then
    log_warn "Hyprland Config: Some plugins failed to install. They can be retried with: hyprpm update && hyprpm enable <plugin>"
fi

log_success "Hyprland Config: Module completed"
exit 0
