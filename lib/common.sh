#!/bin/bash
# Hypr-Setup — Shared library (logging, state, package helpers)
# Provides: log_info, log_success, log_warn, log_error
#           state_set, state_get
#           check_pkg, install_pkg, install_or_skip

# Resolve lib directory relative to this script
COMMON_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Source color definitions
# shellcheck source=lib/colors.sh
source "${COMMON_LIB_DIR}/colors.sh"

# --- Directory and file paths ---
STATE_DIR="${HOME}/.local/share/hypr-setup"
LOG_FILE="${STATE_DIR}/install.log"
STATE_FILE="${STATE_DIR}/state.json"

# --- Ensure log directory exists ---
mkdir -p "${STATE_DIR}"

# --- Logging functions ---
# All log functions output:
#   Terminal: colored [YYYY-MM-DDTHH:MM:SSZ] [LEVEL] message
#   Log file: plain  [YYYY-MM-DDTHH:MM:SSZ] [LEVEL] message

_log() {
    local level="$1"
    local color="$2"
    local message="$3"
    local timestamp
    timestamp="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"

    local plain_line="[${timestamp}] [${level}] ${message}"
    local colored_line="${color}[${timestamp}] [${level}] ${message}${COLOR_RESET}"

    # Write to terminal (colored)
    echo -e "${colored_line}" >&2

    # Append to log file (plain, no color codes)
    echo "${plain_line}" >> "${LOG_FILE}"
}

log_info() {
    _log "INFO" "${COLOR_INFO}" "$*"
}

log_success() {
    _log "OK" "${COLOR_SUCCESS}" "$*"
}

log_warn() {
    _log "WARN" "${COLOR_WARN}" "$*"
}

log_error() {
    _log "ERROR" "${COLOR_ERROR}" "$*"
}

# --- State management ---
# Uses jq to read/write ~/.local/share/hypr-setup/state.json
# Supports dot-notation paths for nested keys (e.g., "modules.preflight.status")

_ensure_state_file() {
    if [[ ! -f "${STATE_FILE}" ]]; then
        echo '{}' > "${STATE_FILE}"
    fi
}

state_set() {
    local key="$1"
    local value="$2"

    _ensure_state_file

    # Convert dot-notation key to jq path (e.g., "modules.preflight.status" → .modules.preflight.status)
    local jq_path=".${key}"

    local tmp
    tmp="$(mktemp)"
    jq --arg v "${value}" "${jq_path} = \$v" "${STATE_FILE}" > "${tmp}" \
        && mv "${tmp}" "${STATE_FILE}"
}

state_get() {
    local key="$1"

    _ensure_state_file

    # Convert dot-notation key to jq path
    local jq_path=".${key}"

    jq -r "${jq_path} // empty" "${STATE_FILE}"
}

# --- Package helpers ---

# check_pkg: check if a package is installed via pacman
# Returns 0 if installed, 1 otherwise
check_pkg() {
    local pkg="$1"
    pacman -Qi "${pkg}" &>/dev/null
}

# install_pkg: install a package using pacman or yay (for AUR)
# Returns 0 on success, 1 on failure
install_pkg() {
    local pkg="$1"

    if check_pkg "${pkg}"; then
        log_info "Package already installed: ${pkg}"
        return 0
    fi

    log_info "Installing package: ${pkg}"

    # Try pacman first
    if sudo pacman -S --noconfirm "${pkg}" &>/dev/null; then
        log_success "Installed: ${pkg}"
        return 0
    fi

    # Fall back to yay for AUR packages
    if command -v yay &>/dev/null; then
        if yay -S --noconfirm "${pkg}" &>/dev/null; then
            log_success "Installed (AUR): ${pkg}"
            return 0
        fi
    fi

    log_error "Failed to install: ${pkg}"
    return 1
}

# install_or_skip: wrapper that calls install_pkg and logs warning on failure
# Always returns 0 (continue-on-failure pattern)
install_or_skip() {
    local pkg="$1"

    if ! install_pkg "${pkg}"; then
        log_warn "Failed to install ${pkg} — continuing"
    fi

    return 0
}
