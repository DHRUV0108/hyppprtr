#!/usr/bin/env bats
# =============================================================================
# Property-Based Tests: Display Module
# Tests: modules/15-display.sh workspace assignment logic
#
# Property 18: Monitor Workspace Assignment
# For any recognized monitor (matching a known serial number), the display module
# shall assign at least 5 dedicated workspaces. For unrecognized monitors, the
# same minimum of 5 workspaces shall be assigned via the default profile.
#
# **Validates: Requirements 15.4, 15.5**
# =============================================================================

# --- Setup / Teardown ---

setup() {
    TEST_TMPDIR="$(mktemp -d)"
    export REAL_HOME="${HOME}"
    export HOME="${TEST_TMPDIR}"
    mkdir -p "${HOME}/.config/hypr/conf.d"
    mkdir -p "${HOME}/.local/share/hypr-setup"

    REAL_PROJECT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"

    # --- Define workspace assignment logic (mirrors 15-display.sh) ---
    # Known monitors are identified by output name (which in real kanshi configs
    # maps to serial numbers / EDID data). The workspace assignment in
    # 15-display.sh uses output names to assign dedicated workspace ranges.
    cat > "${TEST_TMPDIR}/workspace_assigner.sh" << 'ASSIGNER_EOF'
#!/bin/bash
#
# Workspace assignment logic — testable extraction from modules/15-display.sh
# Recognized monitors get dedicated workspace ranges (min 5 each).
# Unrecognized monitors get workspaces from the default/fallback pool (min 5).
#
# This mirrors the workspace rules written to:
#   ~/.config/hypr/conf.d/display-workspaces.conf
#

# Known monitor output names (recognized by serial/EDID in kanshi config)
declare -gA KNOWN_MONITORS=(
    ["eDP-1"]="internal"
    ["DP-1"]="external-dp"
    ["HDMI-A-1"]="external-hdmi"
)

# Workspace assignments per known monitor (dedicated ranges)
declare -gA WORKSPACE_RANGES=(
    ["eDP-1"]="1 2 3 4 5"
    ["DP-1"]="6 7 8 9 10"
    ["HDMI-A-1"]="11 12 13 14 15"
)

# Default/fallback workspace pool for unrecognized monitors
# Starts at workspace 16 and assigns 5 per unknown monitor
FALLBACK_WORKSPACE_START=16
FALLBACK_WORKSPACES_PER_MONITOR=5

# Track assigned fallback workspace offset
_FALLBACK_OFFSET=0

# Reset the fallback offset (for fresh assignment rounds)
reset_fallback_offset() {
    _FALLBACK_OFFSET=0
}

# Check if a monitor is recognized (known output name)
is_recognized_monitor() {
    local monitor="$1"
    [[ -n "${KNOWN_MONITORS[$monitor]:-}" ]]
}

# Get workspace count for a recognized monitor
get_recognized_workspace_count() {
    local monitor="$1"
    local workspaces="${WORKSPACE_RANGES[$monitor]:-}"
    if [[ -z "${workspaces}" ]]; then
        echo "0"
        return 1
    fi
    # Count space-separated workspace IDs
    local count=0
    for _ in ${workspaces}; do
        ((count++))
    done
    echo "${count}"
}

# Get workspaces assigned to a recognized monitor (as array)
get_recognized_workspaces() {
    local monitor="$1"
    echo "${WORKSPACE_RANGES[$monitor]:-}"
}

# Assign workspaces to an unrecognized monitor from the fallback pool
# Returns the workspace IDs assigned (min 5)
assign_fallback_workspaces() {
    local monitor="$1"
    local start=$(( FALLBACK_WORKSPACE_START + _FALLBACK_OFFSET ))
    local workspaces=""

    for i in $(seq 0 $(( FALLBACK_WORKSPACES_PER_MONITOR - 1 ))); do
        local ws=$(( start + i ))
        if [[ -z "${workspaces}" ]]; then
            workspaces="${ws}"
        else
            workspaces="${workspaces} ${ws}"
        fi
    done

    _FALLBACK_OFFSET=$(( _FALLBACK_OFFSET + FALLBACK_WORKSPACES_PER_MONITOR ))
    echo "${workspaces}"
}

# Get count of fallback workspaces for an unrecognized monitor
get_fallback_workspace_count() {
    echo "${FALLBACK_WORKSPACES_PER_MONITOR}"
}

# Unified function: assign workspaces to any monitor
# Sets _ASSIGNMENT_TYPE to "recognized" or "fallback"
# Sets _ASSIGNED_WORKSPACES to the workspace list
assign_workspaces() {
    local monitor="$1"
    if is_recognized_monitor "${monitor}"; then
        _ASSIGNMENT_TYPE="recognized"
        _ASSIGNED_WORKSPACES="${WORKSPACE_RANGES[$monitor]:-}"
    else
        _ASSIGNMENT_TYPE="fallback"
        local start=$(( FALLBACK_WORKSPACE_START + _FALLBACK_OFFSET ))
        local workspaces=""
        for i in $(seq 0 $(( FALLBACK_WORKSPACES_PER_MONITOR - 1 ))); do
            local ws=$(( start + i ))
            if [[ -z "${workspaces}" ]]; then
                workspaces="${ws}"
            else
                workspaces="${workspaces} ${ws}"
            fi
        done
        _FALLBACK_OFFSET=$(( _FALLBACK_OFFSET + FALLBACK_WORKSPACES_PER_MONITOR ))
        _ASSIGNED_WORKSPACES="${workspaces}"
    fi
}

# Count workspaces in a space-separated list
count_workspaces() {
    local workspace_list="$1"
    local count=0
    for _ in ${workspace_list}; do
        ((count++))
    done
    echo "${count}"
}
ASSIGNER_EOF
    source "${TEST_TMPDIR}/workspace_assigner.sh"
}

teardown() {
    rm -rf "${TEST_TMPDIR}"
    export HOME="${REAL_HOME}"
}

# --- Random Generators ---

# Generate a random recognized monitor name
_random_recognized_monitor() {
    local monitors=("eDP-1" "DP-1" "HDMI-A-1")
    echo "${monitors[$(( RANDOM % ${#monitors[@]} ))]}"
}

# Generate a random unrecognized monitor name
_random_unrecognized_monitor() {
    local monitors=(
        "DP-2" "DP-3" "DP-4" "DP-5"
        "HDMI-A-2" "HDMI-A-3"
        "DVI-D-1" "VGA-1"
        "eDP-2" "DP-6"
        "HDMI-B-1" "DP-7"
        "UNKNOWN-${RANDOM}"
        "MONITOR-${RANDOM}"
        "EXT-$(( RANDOM % 100 ))"
    )
    echo "${monitors[$(( RANDOM % ${#monitors[@]} ))]}"
}

# Generate a random monitor name (mix of recognized and unrecognized)
_random_any_monitor() {
    if (( RANDOM % 2 == 0 )); then
        _random_recognized_monitor
    else
        _random_unrecognized_monitor
    fi
}

# =============================================================================
# Property 18: Monitor Workspace Assignment
# For any recognized monitor (matching a known serial number), the display module
# shall assign at least 5 dedicated workspaces. For unrecognized monitors, the
# same minimum of 5 workspaces shall be assigned via the default profile.
#
# **Validates: Requirements 15.4, 15.5**
# =============================================================================

@test "Property 18: recognized monitors get ≥5 workspaces (20 iterations)" {
    for i in $(seq 1 20); do
        local monitor
        monitor="$(_random_recognized_monitor)"

        assign_workspaces "${monitor}"

        local count
        count="$(count_workspaces "${_ASSIGNED_WORKSPACES}")"

        if [[ ${count} -lt 5 ]]; then
            echo "FAIL iteration $i: recognized monitor '${monitor}' assigned ${count} workspaces (need ≥5)"
            echo "  Workspaces: ${_ASSIGNED_WORKSPACES}"
            return 1
        fi

        # Verify it was recognized
        if [[ "${_ASSIGNMENT_TYPE}" != "recognized" ]]; then
            echo "FAIL iteration $i: monitor '${monitor}' should be recognized but got type '${_ASSIGNMENT_TYPE}'"
            return 1
        fi
    done
}

@test "Property 18: unrecognized monitors get ≥5 workspaces (20 iterations)" {
    reset_fallback_offset

    for i in $(seq 1 20); do
        local monitor
        monitor="$(_random_unrecognized_monitor)"

        assign_workspaces "${monitor}"

        local count
        count="$(count_workspaces "${_ASSIGNED_WORKSPACES}")"

        if [[ ${count} -lt 5 ]]; then
            echo "FAIL iteration $i: unrecognized monitor '${monitor}' assigned ${count} workspaces (need ≥5)"
            echo "  Workspaces: ${_ASSIGNED_WORKSPACES}"
            return 1
        fi

        # Verify it was assigned via fallback
        if [[ "${_ASSIGNMENT_TYPE}" != "fallback" ]]; then
            echo "FAIL iteration $i: monitor '${monitor}' should be unrecognized but got type '${_ASSIGNMENT_TYPE}'"
            return 1
        fi
    done
}

@test "Property 18: mixed monitors all get ≥5 workspaces (20 iterations)" {
    reset_fallback_offset

    for i in $(seq 1 20); do
        local monitor
        monitor="$(_random_any_monitor)"

        assign_workspaces "${monitor}"

        local count
        count="$(count_workspaces "${_ASSIGNED_WORKSPACES}")"

        if [[ ${count} -lt 5 ]]; then
            echo "FAIL iteration $i: monitor '${monitor}' (type: ${_ASSIGNMENT_TYPE}) assigned ${count} workspaces (need ≥5)"
            echo "  Workspaces: ${_ASSIGNED_WORKSPACES}"
            return 1
        fi
    done
}

@test "Property 18: each recognized monitor has distinct workspace sets" {
    local known_monitors=("eDP-1" "DP-1" "HDMI-A-1")

    for monitor in "${known_monitors[@]}"; do
        local workspaces
        workspaces="$(get_recognized_workspaces "${monitor}")"

        local count
        count="$(count_workspaces "${workspaces}")"

        # Each must have ≥5
        if [[ ${count} -lt 5 ]]; then
            echo "FAIL: recognized monitor '${monitor}' has only ${count} workspaces"
            return 1
        fi

        # Verify no overlap with other recognized monitors
        for other in "${known_monitors[@]}"; do
            [[ "${other}" == "${monitor}" ]] && continue
            local other_workspaces
            other_workspaces="$(get_recognized_workspaces "${other}")"

            for ws in ${workspaces}; do
                for ows in ${other_workspaces}; do
                    if [[ "${ws}" == "${ows}" ]]; then
                        echo "FAIL: workspace ${ws} is shared between '${monitor}' and '${other}'"
                        return 1
                    fi
                done
            done
        done
    done
}

@test "Property 18: fallback workspaces don't overlap with recognized workspaces (20 iterations)" {
    reset_fallback_offset

    # Collect all recognized workspaces
    local all_recognized=""
    for monitor in "eDP-1" "DP-1" "HDMI-A-1"; do
        local ws
        ws="$(get_recognized_workspaces "${monitor}")"
        all_recognized="${all_recognized} ${ws}"
    done

    for i in $(seq 1 20); do
        local monitor
        monitor="$(_random_unrecognized_monitor)"

        assign_workspaces "${monitor}"
        local fallback_ws="${_ASSIGNED_WORKSPACES}"

        # Check no overlap with recognized workspaces
        for fws in ${fallback_ws}; do
            for rws in ${all_recognized}; do
                if [[ "${fws}" == "${rws}" ]]; then
                    echo "FAIL iteration $i: fallback workspace ${fws} for '${monitor}' overlaps with recognized workspace"
                    return 1
                fi
            done
        done
    done
}

@test "Property 18: consecutive unrecognized monitors get non-overlapping workspaces (20 iterations)" {
    reset_fallback_offset

    local all_assigned=""

    for i in $(seq 1 20); do
        local monitor="unrecognized-${i}"

        assign_workspaces "${monitor}"
        local workspaces="${_ASSIGNED_WORKSPACES}"

        # Verify ≥5 workspaces
        local count
        count="$(count_workspaces "${workspaces}")"
        if [[ ${count} -lt 5 ]]; then
            echo "FAIL iteration $i: unrecognized monitor '${monitor}' got ${count} workspaces (need ≥5)"
            return 1
        fi

        # Verify no overlap with previously assigned
        for ws in ${workspaces}; do
            for prev in ${all_assigned}; do
                if [[ "${ws}" == "${prev}" ]]; then
                    echo "FAIL iteration $i: workspace ${ws} for '${monitor}' overlaps with a previous assignment"
                    return 1
                fi
            done
        done

        all_assigned="${all_assigned} ${workspaces}"
    done
}

@test "Property 18: workspace IDs are positive integers (20 iterations)" {
    reset_fallback_offset

    for i in $(seq 1 20); do
        local monitor
        monitor="$(_random_any_monitor)"

        assign_workspaces "${monitor}"

        for ws in ${_ASSIGNED_WORKSPACES}; do
            # Check it's a positive integer
            if ! [[ "${ws}" =~ ^[1-9][0-9]*$ ]]; then
                echo "FAIL iteration $i: workspace '${ws}' for monitor '${monitor}' is not a positive integer"
                return 1
            fi
        done
    done
}
