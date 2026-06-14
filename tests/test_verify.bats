#!/usr/bin/env bats
# =============================================================================
# Integration Tests: Verification Suite (scripts/verify.sh)
#
# Tests that the verification suite:
# - Reads state.json to determine installed modules
# - Skips checks for uninstalled modules
# - Skips hardware-dependent checks if hardware absent
# - Outputs terminal report card with ✓/✗/⊘ symbols
# - Writes valid JSON report to verification-report.json
# - Includes remediation suggestions for failures
#
# Validates: Requirements 18.1, 18.7, 18.8, 18.9, 18.10, 18.11
# =============================================================================

# --- Setup / Teardown ---

setup() {
    TEST_TMPDIR="$(mktemp -d)"

    export REAL_HOME="${HOME}"
    export HOME="${TEST_TMPDIR}"
    mkdir -p "${HOME}/.local/share/hypr-setup"

    REAL_PROJECT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"
    export PROJECT_ROOT="${REAL_PROJECT}"

    # Create a minimal state.json for testing
    STATE_FILE="${HOME}/.local/share/hypr-setup/state.json"
    export STATE_FILE
}

teardown() {
    rm -rf "${TEST_TMPDIR}"
    export HOME="${REAL_HOME}"
}

# Helper: write a state file with specified modules
_write_state() {
    local json="$1"
    echo "${json}" > "${HOME}/.local/share/hypr-setup/state.json"
}

# =============================================================================
# Test: verify.sh exits with error if state.json missing
# Validates: Requirements 18.1
# =============================================================================

@test "verify.sh exits with error if state.json is missing" {
    rm -f "${HOME}/.local/share/hypr-setup/state.json"

    run bash "${PROJECT_ROOT}/scripts/verify.sh"

    [ "$status" -ne 0 ]
    [[ "$output" == *"State file not found"* ]] || [[ "$output" == *"state.json"* ]]
}

# =============================================================================
# Test: verify.sh skips checks for modules not marked completed
# Validates: Requirements 18.1, 18.7
# =============================================================================

@test "verify.sh skips all checks when no modules completed" {
    _write_state '{
        "version": "1.0.0",
        "hardware": {
            "cpu_arch": "x86_64",
            "gpu_model": "Intel HD Graphics 4400",
            "disk_free_gb": 120,
            "has_touchscreen": false,
            "has_camera": false,
            "model": "HP EliteBook 840 G1"
        },
        "modules": {}
    }'

    run bash "${PROJECT_ROOT}/scripts/verify.sh"

    # Should succeed (no failures, just skips)
    [ "$status" -eq 0 ]
    # Output should contain skip symbols
    [[ "$output" == *"⊘"* ]]
}

# =============================================================================
# Test: verify.sh skips touchscreen when hardware not detected
# Validates: Requirements 18.6, 18.7
# =============================================================================

@test "verify.sh skips touchscreen check when has_touchscreen is false" {
    _write_state '{
        "version": "1.0.0",
        "hardware": {
            "cpu_arch": "x86_64",
            "gpu_model": "Intel HD Graphics 4400",
            "disk_free_gb": 120,
            "has_touchscreen": false,
            "has_camera": false,
            "model": "HP EliteBook 840 G1"
        },
        "modules": {
            "touchscreen": {"status": "completed", "timestamp": "2024-01-15T10:30:00Z"}
        }
    }'

    run bash "${PROJECT_ROOT}/scripts/verify.sh"

    # Touchscreen should be skipped (not failed)
    [[ "$output" == *"⊘"* ]]
    [[ "$output" == *"touchscreen"* ]]
    [[ "$output" == *"hardware not detected"* ]]
}

# =============================================================================
# Test: verify.sh writes valid JSON report
# Validates: Requirements 18.9
# =============================================================================

@test "verify.sh produces valid JSON report file" {
    _write_state '{
        "version": "1.0.0",
        "hardware": {
            "cpu_arch": "x86_64",
            "gpu_model": "Intel HD Graphics 4400",
            "disk_free_gb": 120,
            "has_touchscreen": false,
            "has_camera": false,
            "model": "HP EliteBook 840 G1"
        },
        "modules": {}
    }'

    run bash "${PROJECT_ROOT}/scripts/verify.sh"

    local report="${HOME}/.local/share/hypr-setup/verification-report.json"
    [ -f "${report}" ]

    # Validate JSON structure with jq
    run jq '.' "${report}"
    [ "$status" -eq 0 ]
}

# =============================================================================
# Test: JSON report contains required schema fields
# Validates: Requirements 18.9
# =============================================================================

@test "verify.sh JSON report contains version, timestamp, results, summary" {
    _write_state '{
        "version": "1.0.0",
        "hardware": {
            "cpu_arch": "x86_64",
            "gpu_model": "Intel HD Graphics 4400",
            "disk_free_gb": 120,
            "has_touchscreen": false,
            "has_camera": false,
            "model": "HP EliteBook 840 G1"
        },
        "modules": {}
    }'

    bash "${PROJECT_ROOT}/scripts/verify.sh" 2>/dev/null || true

    local report="${HOME}/.local/share/hypr-setup/verification-report.json"

    # Check required top-level keys exist
    run jq -e '.version' "${report}"
    [ "$status" -eq 0 ]

    run jq -e '.timestamp' "${report}"
    [ "$status" -eq 0 ]

    run jq -e '.results' "${report}"
    [ "$status" -eq 0 ]

    run jq -e '.summary' "${report}"
    [ "$status" -eq 0 ]

    # Check summary has pass/fail/skipped counts
    run jq -e '.summary.pass' "${report}"
    [ "$status" -eq 0 ]

    run jq -e '.summary.fail' "${report}"
    [ "$status" -eq 0 ]

    run jq -e '.summary.skipped' "${report}"
    [ "$status" -eq 0 ]
}

# =============================================================================
# Test: JSON report results have correct structure per entry
# Validates: Requirements 18.9, 18.10
# =============================================================================

@test "verify.sh JSON report results have component and status fields" {
    _write_state '{
        "version": "1.0.0",
        "hardware": {
            "cpu_arch": "x86_64",
            "gpu_model": "Intel HD Graphics 4400",
            "disk_free_gb": 120,
            "has_touchscreen": false,
            "has_camera": false,
            "model": "HP EliteBook 840 G1"
        },
        "modules": {
            "touchscreen": {"status": "completed", "timestamp": "2024-01-15T10:30:00Z"}
        }
    }'

    bash "${PROJECT_ROOT}/scripts/verify.sh" 2>/dev/null || true

    local report="${HOME}/.local/share/hypr-setup/verification-report.json"

    # Every result should have "component" and "status"
    local invalid_results
    invalid_results=$(jq '[.results[] | select(.component == null or .status == null)] | length' "${report}")
    [ "${invalid_results}" -eq 0 ]

    # Status values should be one of: pass, fail, skipped
    local invalid_statuses
    invalid_statuses=$(jq '[.results[] | select(.status != "pass" and .status != "fail" and .status != "skipped")] | length' "${report}")
    [ "${invalid_statuses}" -eq 0 ]
}

# =============================================================================
# Test: Report summary counts match results array
# Validates: Requirements 18.8, 18.9
# =============================================================================

@test "verify.sh JSON report summary counts match actual results" {
    _write_state '{
        "version": "1.0.0",
        "hardware": {
            "cpu_arch": "x86_64",
            "gpu_model": "Intel HD Graphics 4400",
            "disk_free_gb": 120,
            "has_touchscreen": false,
            "has_camera": false,
            "model": "HP EliteBook 840 G1"
        },
        "modules": {}
    }'

    bash "${PROJECT_ROOT}/scripts/verify.sh" 2>/dev/null || true

    local report="${HOME}/.local/share/hypr-setup/verification-report.json"

    # Count results by status
    local actual_pass actual_fail actual_skip
    actual_pass=$(jq '[.results[] | select(.status == "pass")] | length' "${report}")
    actual_fail=$(jq '[.results[] | select(.status == "fail")] | length' "${report}")
    actual_skip=$(jq '[.results[] | select(.status == "skipped")] | length' "${report}")

    # Get summary counts
    local summary_pass summary_fail summary_skip
    summary_pass=$(jq '.summary.pass' "${report}")
    summary_fail=$(jq '.summary.fail' "${report}")
    summary_skip=$(jq '.summary.skipped' "${report}")

    # They should match
    [ "${actual_pass}" -eq "${summary_pass}" ]
    [ "${actual_fail}" -eq "${summary_fail}" ]
    [ "${actual_skip}" -eq "${summary_skip}" ]
}

# =============================================================================
# Test: Terminal output includes report card symbols
# Validates: Requirements 18.8
# =============================================================================

@test "verify.sh terminal output includes pass/fail/skip symbols" {
    _write_state '{
        "version": "1.0.0",
        "hardware": {
            "cpu_arch": "x86_64",
            "gpu_model": "Intel HD Graphics 4400",
            "disk_free_gb": 120,
            "has_touchscreen": true,
            "has_camera": true,
            "model": "HP EliteBook 840 G1"
        },
        "modules": {
            "base-packages": {"status": "completed", "timestamp": "2024-01-15T10:30:00Z"}
        }
    }'

    run bash "${PROJECT_ROOT}/scripts/verify.sh"

    # Output should contain at least one of the symbols (pass, fail, or skip)
    [[ "$output" == *"✓"* ]] || [[ "$output" == *"✗"* ]] || [[ "$output" == *"⊘"* ]]
}

# =============================================================================
# Test: Failed checks include remediation in JSON
# Validates: Requirements 18.10
# =============================================================================

@test "verify.sh includes remediation suggestions for failed checks" {
    _write_state '{
        "version": "1.0.0",
        "hardware": {
            "cpu_arch": "x86_64",
            "gpu_model": "Intel HD Graphics 4400",
            "disk_free_gb": 120,
            "has_touchscreen": false,
            "has_camera": false,
            "model": "HP EliteBook 840 G1"
        },
        "modules": {
            "base-packages": {"status": "completed", "timestamp": "2024-01-15T10:30:00Z"}
        }
    }'

    bash "${PROJECT_ROOT}/scripts/verify.sh" 2>/dev/null || true

    local report="${HOME}/.local/share/hypr-setup/verification-report.json"

    # Any failed result should have a non-empty remediation field
    local fails_without_remediation
    fails_without_remediation=$(jq '[.results[] | select(.status == "fail" and (.remediation == null or .remediation == ""))] | length' "${report}")
    [ "${fails_without_remediation}" -eq 0 ]
}

# =============================================================================
# Test: Skipped results include a reason
# Validates: Requirements 18.7
# =============================================================================

@test "verify.sh includes reason for skipped checks" {
    _write_state '{
        "version": "1.0.0",
        "hardware": {
            "cpu_arch": "x86_64",
            "gpu_model": "Intel HD Graphics 4400",
            "disk_free_gb": 120,
            "has_touchscreen": false,
            "has_camera": false,
            "model": "HP EliteBook 840 G1"
        },
        "modules": {
            "touchscreen": {"status": "completed", "timestamp": "2024-01-15T10:30:00Z"}
        }
    }'

    bash "${PROJECT_ROOT}/scripts/verify.sh" 2>/dev/null || true

    local report="${HOME}/.local/share/hypr-setup/verification-report.json"

    # All skipped results should have a "reason" field
    local skipped_without_reason
    skipped_without_reason=$(jq '[.results[] | select(.status == "skipped" and (.reason == null or .reason == ""))] | length' "${report}")
    [ "${skipped_without_reason}" -eq 0 ]
}
