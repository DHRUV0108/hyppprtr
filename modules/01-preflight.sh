#!/bin/bash
#
# Hypr-Setup — Module 01: Preflight Checks
#
# Validates system state before installation:
#   1. Verify Arch Linux (pacman query)
#   2. Verify network connectivity (archlinux.org, 10s timeout)
#   3. Verify 50GB free disk space on root
#   4. Backup existing Hyprland configs if present
#
# On any check failure: log specific reason and exit non-zero.
# Requirements: 2.1, 2.2, 2.3, 2.4, 2.5
#

# --- 1. Verify Arch Linux ---
log_info "Preflight: Verifying Arch Linux installation..."

if ! pacman -Q pacman &>/dev/null; then
    log_error "Preflight FAILED: Not running Arch Linux (pacman query failed)"
    exit 1
fi

log_success "Preflight: Arch Linux verified"

# --- 2. Verify network connectivity ---
log_info "Preflight: Checking network connectivity..."

if ! curl -s --max-time 10 https://archlinux.org > /dev/null 2>&1; then
    log_error "Preflight FAILED: No network connectivity (could not reach archlinux.org within 10s)"
    exit 1
fi

log_success "Preflight: Network connectivity verified"

# --- 3. Verify 50GB free disk space on root ---
log_info "Preflight: Checking disk space on root filesystem..."

# Get available space in GB on root partition
disk_free_kb=$(df --output=avail / 2>/dev/null | tail -1 | tr -d ' ')
disk_free_gb=$((disk_free_kb / 1048576))

if [[ "${disk_free_gb}" -lt 50 ]]; then
    log_error "Preflight FAILED: Insufficient disk space on root (${disk_free_gb}GB available, 50GB required)"
    exit 1
fi

log_success "Preflight: Disk space OK (${disk_free_gb}GB available)"

# --- 4. Backup existing Hyprland-related configs ---
log_info "Preflight: Checking for existing Hyprland configurations..."

backup_dirs=(
    "${HOME}/.config/hypr"
    "${HOME}/.config/waybar"
    "${HOME}/.config/swaync"
)

dirs_to_backup=()
for dir in "${backup_dirs[@]}"; do
    if [[ -d "$dir" ]]; then
        dirs_to_backup+=("$dir")
    fi
done

if [[ ${#dirs_to_backup[@]} -gt 0 ]]; then
    backup_timestamp=$(date -u +"%Y%m%dT%H%M%SZ")
    backup_dest="${HOME}/.config/hypr-setup-backup/${backup_timestamp}"
    mkdir -p "${backup_dest}"

    for dir in "${dirs_to_backup[@]}"; do
        dir_name=$(basename "$dir")
        log_info "Preflight: Backing up ${dir} → ${backup_dest}/${dir_name}/"
        cp -a "$dir" "${backup_dest}/${dir_name}"
    done

    log_success "Preflight: Existing configs backed up to ${backup_dest}"
else
    log_info "Preflight: No existing Hyprland configs found — no backup needed"
fi

# --- All checks passed ---
log_success "Preflight: All checks passed"
exit 0
