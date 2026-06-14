#!/bin/bash
# Hypr-Setup — Hardware detection utilities
# Detects CPU arch, GPU model, disk free space, touchscreen, camera, laptop model
# and stores results in state.json under the "hardware" key.

# Guard against double-sourcing
[[ -n "${_HARDWARE_SH_LOADED:-}" ]] && return 0
_HARDWARE_SH_LOADED=1

# Source common library for logging and state file paths
HARDWARE_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${HARDWARE_LIB_DIR}/common.sh"

# --------------------------------------------------------------------------
# detect_cpu_arch — returns CPU architecture string (e.g., "x86_64")
# --------------------------------------------------------------------------
detect_cpu_arch() {
    local arch
    arch="$(uname -m)"
    echo "${arch}"
}

# --------------------------------------------------------------------------
# detect_gpu_model — parses lspci for VGA/3D/Display controller
# Falls back to "unknown" if lspci is unavailable or no device found
# --------------------------------------------------------------------------
detect_gpu_model() {
    local gpu="unknown"
    if command -v lspci &>/dev/null; then
        gpu="$(lspci | grep -i 'vga\|3d\|display' | head -1 | sed 's/.*: //')" || true
        gpu="$(echo "${gpu}" | xargs)"
    fi
    [[ -z "${gpu}" ]] && gpu="unknown"
    echo "${gpu}"
}

# --------------------------------------------------------------------------
# detect_disk_free — returns free space on root filesystem in GB (integer)
# Uses df with --output=avail (KiB) and divides by 1048576 for GB
# --------------------------------------------------------------------------
detect_disk_free() {
    local avail_kb avail_gb
    avail_kb="$(df --output=avail / 2>/dev/null | tail -1 | tr -d ' ')"
    if [[ -n "${avail_kb}" && "${avail_kb}" =~ ^[0-9]+$ ]]; then
        avail_gb=$(( avail_kb / 1048576 ))
    else
        avail_gb=0
    fi
    echo "${avail_gb}"
}

# --------------------------------------------------------------------------
# detect_touchscreen — checks for touchscreen input devices
# Scans /sys/class/input/*/name for entries containing "touch"
# Returns "true" if found, "false" otherwise
# --------------------------------------------------------------------------
detect_touchscreen() {
    local has_touch="false"
    if grep -rql -i "touch" /sys/class/input/*/name 2>/dev/null; then
        has_touch="true"
    fi
    echo "${has_touch}"
}

# --------------------------------------------------------------------------
# detect_camera — checks for video capture devices (/dev/video*)
# Returns "true" if found, "false" otherwise
# --------------------------------------------------------------------------
detect_camera() {
    local has_camera="false"
    if ls /dev/video* &>/dev/null; then
        has_camera="true"
    fi
    echo "${has_camera}"
}

# --------------------------------------------------------------------------
# detect_laptop_model — reads product name from DMI data
# Tries /sys/class/dmi/id/product_name first, falls back to dmidecode
# Returns "unknown" if all methods fail
# --------------------------------------------------------------------------
detect_laptop_model() {
    local model="unknown"
    if [[ -r /sys/class/dmi/id/product_name ]]; then
        model="$(cat /sys/class/dmi/id/product_name 2>/dev/null | xargs)"
    elif command -v dmidecode &>/dev/null; then
        model="$(sudo dmidecode -s system-product-name 2>/dev/null | xargs)" || true
    fi
    [[ -z "${model}" ]] && model="unknown"
    echo "${model}"
}

# --------------------------------------------------------------------------
# _state_set_hardware — writes the complete hardware object to state.json
# Builds a proper nested JSON object matching the design doc schema:
#   { "hardware": { "cpu_arch": "...", "gpu_model": "...", ... } }
# Uses jq to merge into the existing state file.
# --------------------------------------------------------------------------
_state_set_hardware() {
    local cpu_arch="$1"
    local gpu_model="$2"
    local disk_free_gb="$3"
    local has_touchscreen="$4"
    local has_camera="$5"
    local laptop_model="$6"

    _ensure_state_file

    local tmp
    tmp="$(mktemp)"

    jq \
        --arg cpu_arch "${cpu_arch}" \
        --arg gpu_model "${gpu_model}" \
        --argjson disk_free_gb "${disk_free_gb}" \
        --argjson has_touchscreen "${has_touchscreen}" \
        --argjson has_camera "${has_camera}" \
        --arg model "${laptop_model}" \
        '.hardware = {
            "cpu_arch": $cpu_arch,
            "gpu_model": $gpu_model,
            "disk_free_gb": $disk_free_gb,
            "has_touchscreen": $has_touchscreen,
            "has_camera": $has_camera,
            "model": $model
        }' "${STATE_FILE}" > "${tmp}" && mv "${tmp}" "${STATE_FILE}"
}

# --------------------------------------------------------------------------
# detect_hardware — main entry point: runs all detection and stores results
# Called by the installer to populate the hardware key in state.json.
# --------------------------------------------------------------------------
detect_hardware() {
    log_info "Detecting hardware..."

    local cpu_arch gpu_model disk_free_gb has_touchscreen has_camera laptop_model

    cpu_arch="$(detect_cpu_arch)"
    log_info "CPU architecture: ${cpu_arch}"

    gpu_model="$(detect_gpu_model)"
    log_info "GPU model: ${gpu_model}"

    disk_free_gb="$(detect_disk_free)"
    log_info "Disk free space: ${disk_free_gb} GB"

    has_touchscreen="$(detect_touchscreen)"
    log_info "Touchscreen detected: ${has_touchscreen}"

    has_camera="$(detect_camera)"
    log_info "Camera detected: ${has_camera}"

    laptop_model="$(detect_laptop_model)"
    log_info "Laptop model: ${laptop_model}"

    # Store all results as a nested JSON object in state.json
    _state_set_hardware \
        "${cpu_arch}" \
        "${gpu_model}" \
        "${disk_free_gb}" \
        "${has_touchscreen}" \
        "${has_camera}" \
        "${laptop_model}"

    log_success "Hardware detection complete"
}
