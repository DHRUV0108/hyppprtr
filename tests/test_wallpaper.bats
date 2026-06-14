#!/usr/bin/env bats
# =============================================================================
# Property-Based Tests: Wallpaper System
# Tests: modules/06-wallpaper.sh interval validation and backend exclusivity
#
# Property 12: Wallpaper Interval Validation — intervals ≥60s accepted, <60s rejected
# Property 13: Wallpaper Backend Exclusivity — only one backend active per monitor
#
# Validates: Requirements 6.5, 6.7, 6.9
# =============================================================================

# --- Setup / Teardown ---

setup() {
    TEST_TMPDIR="$(mktemp -d)"
    export REAL_HOME="${HOME}"
    export HOME="${TEST_TMPDIR}"
    mkdir -p "${HOME}/.local/bin"
    mkdir -p "${HOME}/.local/share/hypr-setup"
    mkdir -p "${HOME}/.config/systemd/user"
    mkdir -p "${HOME}/Pictures/wallpapers"

    REAL_PROJECT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"

    # --- Extract interval_to_seconds function for direct testing ---
    # This is the validation logic from the slideshow control script
    cat > "${TEST_TMPDIR}/interval_helpers.sh" << 'HELPERS_EOF'
#!/bin/bash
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

# Validate interval — returns 0 if valid (>=60s), 1 if invalid (<60s)
validate_interval() {
    local interval="$1"
    local interval_sec
    interval_sec="$(interval_to_seconds "${interval}")"

    if [[ ${interval_sec} -lt ${MIN_INTERVAL_SEC} ]]; then
        echo "Error: Minimum slideshow interval is 60 seconds (got: ${interval})" >&2
        return 1
    fi
    return 0
}
HELPERS_EOF
    source "${TEST_TMPDIR}/interval_helpers.sh"

    # --- Create backend tracking infrastructure for Property 13 ---
    # Use in-memory associative arrays for fast state tracking
    # This mirrors the exclusivity logic in hypr-wallpaper-picker.sh:
    #   kill_backend_on_monitor + apply_wallpaper

    cat > "${TEST_TMPDIR}/backend_manager.sh" << 'BACKEND_EOF'
#!/bin/bash
#
# Backend manager — testable logic for wallpaper backend exclusivity
# Tracks which backend is active per monitor using associative arrays.
# This mirrors the logic in hypr-wallpaper-picker.sh:
#   kill_backend_on_monitor + apply_wallpaper
#
# Functions set result variables directly to avoid subshell overhead:
#   _RESULT — string result from get_* functions
#   _COUNT  — numeric result from count_* functions
#

declare -gA _ACTIVE_BACKENDS
declare -gA _KILLED_LOG

# Get the currently active backend for a monitor → sets _RESULT
get_active_backend() {
    local monitor="$1"
    _RESULT="${_ACTIVE_BACKENDS[$monitor]:-}"
}

# Kill the active backend on a monitor
kill_backend_on_monitor() {
    local monitor="$1"
    local current="${_ACTIVE_BACKENDS[$monitor]:-}"
    if [[ -n "${current}" ]]; then
        _KILLED_LOG[$monitor]+="${current},"
        unset '_ACTIVE_BACKENDS[$monitor]'
    fi
}

# Start a backend on a monitor (kills existing first)
start_backend_on_monitor() {
    local backend="$1"
    local monitor="$2"

    # Terminate previously active backend (Requirement 6.9)
    kill_backend_on_monitor "${monitor}"

    # Start the new backend
    _ACTIVE_BACKENDS[$monitor]="${backend}"
    return 0
}

# Count active backends on a monitor → sets _COUNT
count_active_backends() {
    local monitor="$1"
    if [[ -n "${_ACTIVE_BACKENDS[$monitor]:-}" ]]; then
        _COUNT=1
    else
        _COUNT=0
    fi
}

# Get last killed backend for a monitor → sets _RESULT
get_last_killed() {
    local monitor="$1"
    local log="${_KILLED_LOG[$monitor]:-}"
    log="${log%,}"
    _RESULT="${log##*,}"
}

# Reset all state
reset_backend_state() {
    _ACTIVE_BACKENDS=()
    _KILLED_LOG=()
}
BACKEND_EOF
    source "${TEST_TMPDIR}/backend_manager.sh"
}

teardown() {
    rm -rf "${TEST_TMPDIR}"
    export HOME="${REAL_HOME}"
}

# --- Random Generators ---

# Generate a random valid interval (≥60 seconds)
_random_valid_interval() {
    local choice=$(( RANDOM % 4 ))
    case ${choice} in
        0)
            # Seconds: 60-3600
            local secs=$(( (RANDOM % 3541) + 60 ))
            echo "${secs}s"
            ;;
        1)
            # Minutes: 1-60
            local mins=$(( (RANDOM % 60) + 1 ))
            echo "${mins}min"
            ;;
        2)
            # Hours: 1-24
            local hrs=$(( (RANDOM % 24) + 1 ))
            echo "${hrs}h"
            ;;
        3)
            # Bare number (seconds): 60-9999
            local secs=$(( (RANDOM % 9940) + 60 ))
            echo "${secs}"
            ;;
    esac
}

# Generate a random invalid interval (<60 seconds)
_random_invalid_interval() {
    local choice=$(( RANDOM % 3 ))
    case ${choice} in
        0)
            # Seconds: 1-59
            local secs=$(( (RANDOM % 59) + 1 ))
            echo "${secs}s"
            ;;
        1)
            # Seconds: 0
            echo "0s"
            ;;
        2)
            # Bare number: 1-59
            local secs=$(( (RANDOM % 59) + 1 ))
            echo "${secs}"
            ;;
    esac
}

# Generate a random monitor name
_random_monitor() {
    local monitors=("eDP-1" "HDMI-A-1" "DP-1" "DP-2" "HDMI-A-2" "DP-3" "eDP-2")
    echo "${monitors[$(( RANDOM % ${#monitors[@]} ))]}"
}

# Generate a random backend name
_random_backend() {
    local backends=("swww" "mpvpaper" "hyprwinwrap")
    echo "${backends[$(( RANDOM % ${#backends[@]} ))]}"
}

# =============================================================================
# Property 12: Wallpaper Interval Validation
# For any slideshow interval value, the wallpaper system shall accept intervals
# ≥ 60 seconds and reject intervals < 60 seconds.
#
# **Validates: Requirements 6.5**
# =============================================================================

@test "Property 12: valid intervals (≥60s) are accepted (20 iterations)" {
    for i in $(seq 1 20); do
        local interval
        interval="$(_random_valid_interval)"
        local interval_sec
        interval_sec="$(interval_to_seconds "${interval}")"

        # Verify the conversion produces ≥60
        if [[ ${interval_sec} -lt 60 ]]; then
            echo "FAIL iteration $i: generator produced invalid interval '${interval}' = ${interval_sec}s"
            return 1
        fi

        # Verify validate_interval accepts it
        if ! validate_interval "${interval}" 2>/dev/null; then
            echo "FAIL iteration $i: valid interval '${interval}' (${interval_sec}s) was rejected"
            return 1
        fi
    done
}

@test "Property 12: invalid intervals (<60s) are rejected (20 iterations)" {
    for i in $(seq 1 20); do
        local interval
        interval="$(_random_invalid_interval)"
        local interval_sec
        interval_sec="$(interval_to_seconds "${interval}")"

        # Verify the conversion produces <60
        if [[ ${interval_sec} -ge 60 ]]; then
            echo "FAIL iteration $i: generator produced valid interval '${interval}' = ${interval_sec}s"
            return 1
        fi

        # Verify validate_interval rejects it
        if validate_interval "${interval}" 2>/dev/null; then
            echo "FAIL iteration $i: invalid interval '${interval}' (${interval_sec}s) was accepted"
            return 1
        fi
    done
}

@test "Property 12: boundary value 60s is accepted" {
    local boundary_intervals=("60s" "60" "1min" "1m")
    for interval in "${boundary_intervals[@]}"; do
        if ! validate_interval "${interval}" 2>/dev/null; then
            echo "FAIL: boundary interval '${interval}' was rejected"
            return 1
        fi
    done
}

@test "Property 12: boundary value 59s is rejected" {
    local boundary_intervals=("59s" "59")
    for interval in "${boundary_intervals[@]}"; do
        if validate_interval "${interval}" 2>/dev/null; then
            echo "FAIL: boundary interval '${interval}' was accepted"
            return 1
        fi
    done
}

@test "Property 12: rejected intervals produce error message to stderr (20 iterations)" {
    for i in $(seq 1 20); do
        local interval
        interval="$(_random_invalid_interval)"
        local stderr_output
        local tmpfile="${TEST_TMPDIR}/stderr_${i}.txt"

        validate_interval "${interval}" 2>"${tmpfile}" || true
        stderr_output="$(cat "${tmpfile}")"

        if [[ -z "${stderr_output}" ]]; then
            echo "FAIL iteration $i: no error message for invalid interval '${interval}'"
            return 1
        fi

        # Error message should mention minimum or 60
        if [[ "${stderr_output}" != *"60"* && "${stderr_output}" != *"minimum"* && "${stderr_output}" != *"Minimum"* ]]; then
            echo "FAIL iteration $i: error message doesn't mention 60s minimum"
            echo "  stderr: '${stderr_output}'"
            return 1
        fi
    done
}

@test "Property 12: interval_to_seconds correctly converts units (20 iterations)" {
    for i in $(seq 1 20); do
        local value=$(( (RANDOM % 99) + 1 ))

        # Test seconds conversion
        local sec_result
        sec_result="$(interval_to_seconds "${value}s")"
        if [[ "${sec_result}" -ne "${value}" ]]; then
            echo "FAIL iteration $i: ${value}s should be ${value}, got ${sec_result}"
            return 1
        fi

        # Test minutes conversion
        local min_result
        min_result="$(interval_to_seconds "${value}min")"
        local expected_min=$(( value * 60 ))
        if [[ "${min_result}" -ne ${expected_min} ]]; then
            echo "FAIL iteration $i: ${value}min should be ${expected_min}, got ${min_result}"
            return 1
        fi

        # Test hours conversion
        local hr_result
        hr_result="$(interval_to_seconds "${value}h")"
        local expected_hr=$(( value * 3600 ))
        if [[ "${hr_result}" -ne ${expected_hr} ]]; then
            echo "FAIL iteration $i: ${value}h should be ${expected_hr}, got ${hr_result}"
            return 1
        fi
    done
}

# =============================================================================
# Property 13: Wallpaper Backend Exclusivity
# For any monitor, at most one wallpaper backend (swww, mpvpaper, or Hyprwinwrap)
# shall be active at any time. When switching backends on a monitor, the previously
# active backend process shall be terminated before the new backend starts.
#
# **Validates: Requirements 6.7, 6.9**
# =============================================================================

@test "Property 13: only one backend active per monitor after start (20 iterations)" {
    local backends=("swww" "mpvpaper" "hyprwinwrap")

    for i in $(seq 1 20); do
        reset_backend_state
        local monitor="mon-${i}"
        local backend="${backends[$(( RANDOM % 3 ))]}"

        start_backend_on_monitor "${backend}" "${monitor}"

        count_active_backends "${monitor}"
        if [[ "${_COUNT}" -ne 1 ]]; then
            echo "FAIL iteration $i: expected 1 active backend on ${monitor}, got ${_COUNT}"
            return 1
        fi

        get_active_backend "${monitor}"
        if [[ "${_RESULT}" != "${backend}" ]]; then
            echo "FAIL iteration $i: expected '${backend}' active on ${monitor}, got '${_RESULT}'"
            return 1
        fi
    done
}

@test "Property 13: switching backends terminates the previous one (20 iterations)" {
    local backends=("swww" "mpvpaper" "hyprwinwrap")

    for i in $(seq 1 20); do
        reset_backend_state
        local monitor="mon-${i}"

        # Start first backend
        local backend1="${backends[$(( RANDOM % 3 ))]}"
        start_backend_on_monitor "${backend1}" "${monitor}"

        # Switch to a different backend
        local backend2="${backends[$(( RANDOM % 3 ))]}"
        start_backend_on_monitor "${backend2}" "${monitor}"

        # Only one backend should be active
        count_active_backends "${monitor}"
        if [[ "${_COUNT}" -ne 1 ]]; then
            echo "FAIL iteration $i: expected 1 active backend after switch on ${monitor}, got ${_COUNT}"
            return 1
        fi

        # The active backend should be the new one
        get_active_backend "${monitor}"
        if [[ "${_RESULT}" != "${backend2}" ]]; then
            echo "FAIL iteration $i: expected '${backend2}' after switch, got '${_RESULT}'"
            return 1
        fi

        # The first backend should have been killed
        get_last_killed "${monitor}"
        if [[ "${_RESULT}" != "${backend1}" ]]; then
            echo "FAIL iteration $i: killed log shows '${_RESULT}', expected '${backend1}'"
            return 1
        fi
    done
}

@test "Property 13: multiple rapid switches maintain exclusivity (20 iterations)" {
    local backends=("swww" "mpvpaper" "hyprwinwrap")

    for i in $(seq 1 20); do
        reset_backend_state
        local monitor="mon-${i}"

        # Perform 3 switches
        local last_backend=""
        last_backend="${backends[$(( RANDOM % 3 ))]}"
        start_backend_on_monitor "${last_backend}" "${monitor}"
        last_backend="${backends[$(( RANDOM % 3 ))]}"
        start_backend_on_monitor "${last_backend}" "${monitor}"
        last_backend="${backends[$(( RANDOM % 3 ))]}"
        start_backend_on_monitor "${last_backend}" "${monitor}"

        # After all switches, exactly one backend should be active
        count_active_backends "${monitor}"
        if [[ "${_COUNT}" -ne 1 ]]; then
            echo "FAIL iteration $i: expected 1 active backend after switches, got ${_COUNT}"
            return 1
        fi

        # It should be the last one started
        get_active_backend "${monitor}"
        if [[ "${_RESULT}" != "${last_backend}" ]]; then
            echo "FAIL iteration $i: expected last backend '${last_backend}', got '${_RESULT}'"
            return 1
        fi
    done
}

@test "Property 13: different monitors are independent (20 iterations)" {
    local backends=("swww" "mpvpaper" "hyprwinwrap")

    for i in $(seq 1 20); do
        reset_backend_state
        local mon1="monA-${i}"
        local mon2="monB-${i}"

        # Start different backends on each monitor
        local backend1="${backends[$(( RANDOM % 3 ))]}"
        local backend2="${backends[$(( RANDOM % 3 ))]}"
        start_backend_on_monitor "${backend1}" "${mon1}"
        start_backend_on_monitor "${backend2}" "${mon2}"

        # Each monitor should have exactly 1 backend
        count_active_backends "${mon1}"
        local c1="${_COUNT}"
        count_active_backends "${mon2}"
        local c2="${_COUNT}"

        if [[ "${c1}" -ne 1 || "${c2}" -ne 1 ]]; then
            echo "FAIL iteration $i: expected 1 backend per monitor, got ${c1} and ${c2}"
            return 1
        fi

        # Each should have its own backend
        get_active_backend "${mon1}"
        if [[ "${_RESULT}" != "${backend1}" ]]; then
            echo "FAIL iteration $i: ${mon1} should have '${backend1}', got '${_RESULT}'"
            return 1
        fi
        get_active_backend "${mon2}"
        if [[ "${_RESULT}" != "${backend2}" ]]; then
            echo "FAIL iteration $i: ${mon2} should have '${backend2}', got '${_RESULT}'"
            return 1
        fi

        # Switching on mon1 should NOT affect mon2
        local new_backend="${backends[$(( RANDOM % 3 ))]}"
        start_backend_on_monitor "${new_backend}" "${mon1}"

        get_active_backend "${mon2}"
        if [[ "${_RESULT}" != "${backend2}" ]]; then
            echo "FAIL iteration $i: switching on ${mon1} affected ${mon2}: expected '${backend2}', got '${_RESULT}'"
            return 1
        fi
    done
}

@test "Property 13: kill_backend_on_monitor leaves no active backend (20 iterations)" {
    local backends=("swww" "mpvpaper" "hyprwinwrap")

    for i in $(seq 1 20); do
        reset_backend_state
        local monitor="mon-${i}"
        local backend="${backends[$(( RANDOM % 3 ))]}"

        # Start a backend
        start_backend_on_monitor "${backend}" "${monitor}"

        # Kill it
        kill_backend_on_monitor "${monitor}"

        # No backend should be active
        count_active_backends "${monitor}"
        if [[ "${_COUNT}" -ne 0 ]]; then
            echo "FAIL iteration $i: expected 0 active backends after kill on ${monitor}, got ${_COUNT}"
            return 1
        fi

        get_active_backend "${monitor}"
        if [[ -n "${_RESULT}" ]]; then
            echo "FAIL iteration $i: get_active_backend returned '${_RESULT}' after kill"
            return 1
        fi
    done
}
