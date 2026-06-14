#!/usr/bin/env bats
# =============================================================================
# Integration Tests: Installer End-to-End Flow
#
# Tests the full installer pipeline in a controlled environment:
#   1. Preflight checks detect issues in controlled environments
#   2. Module skip/resume with state.json manipulation (idempotency)
#   3. Verification suite produces valid JSON report
#
# Property 19: Idempotent execution — completed modules in state.json
#              are not re-executed.
#
# Validates: Requirements 1.1, 1.9, 18.8, 18.9, 20.3
# =============================================================================

# --- Setup / Teardown ---

setup() {
    TEST_TMPDIR="$(mktemp -d)"
    export REAL_HOME="${HOME}"
    export HOME="${TEST_TMPDIR}/fakehome"
    mkdir -p "${HOME}/.local/share/hypr-setup"

    REAL_PROJECT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"
    export PROJECT_ROOT="${REAL_PROJECT}"

    # Create isolated test project directory
    export TEST_PROJECT_DIR="${TEST_TMPDIR}/project"
    mkdir -p "${TEST_PROJECT_DIR}"/{lib,modules,assets,scripts}

    # Copy real libraries
    cp "${REAL_PROJECT}/lib/colors.sh" "${TEST_PROJECT_DIR}/lib/"
    cp "${REAL_PROJECT}/lib/common.sh" "${TEST_PROJECT_DIR}/lib/"

    # Stub hardware.sh (no real hardware in CI)
    cat > "${TEST_PROJECT_DIR}/lib/hardware.sh" << 'HWEOF'
#!/bin/bash
[[ -n "${_HARDWARE_SH_LOADED:-}" ]] && return 0
_HARDWARE_SH_LOADED=1
HARDWARE_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${HARDWARE_LIB_DIR}/common.sh"
detect_disk_free() { echo "100"; }
detect_hardware() { log_info "Hardware detection stubbed for testing"; }
HWEOF

    # Minimal banner
    echo "INTEGRATION TEST BANNER" > "${TEST_PROJECT_DIR}/assets/banner.txt"

    # Copy install.sh and patch interactive prompts
    cp "${REAL_PROJECT}/install.sh" "${TEST_PROJECT_DIR}/install.sh"
    chmod +x "${TEST_PROJECT_DIR}/install.sh"
    sed -i 's/read -r response/response="y"/' "${TEST_PROJECT_DIR}/install.sh"

    # Copy verify.sh for verification suite tests
    cp "${REAL_PROJECT}/scripts/verify.sh" "${TEST_PROJECT_DIR}/scripts/verify.sh"
    chmod +x "${TEST_PROJECT_DIR}/scripts/verify.sh"
}

teardown() {
    rm -rf "${TEST_TMPDIR}"
    export HOME="${REAL_HOME}"
}

# --- Helpers ---

# Create a module that exits with success and prints its name
_create_module() {
    local prefix="$1" name="$2" exit_code="${3:-0}"
    cat > "${TEST_PROJECT_DIR}/modules/${prefix}-${name}.sh" << EOF
#!/bin/bash
echo "EXECUTED:${name}"
exit ${exit_code}
EOF
    chmod +x "${TEST_PROJECT_DIR}/modules/${prefix}-${name}.sh"
}

# Write a state.json with given content
_write_state() {
    echo "$1" > "${HOME}/.local/share/hypr-setup/state.json"
}

# Run the installer from test project dir
_run_installer() {
    cd "${TEST_PROJECT_DIR}" && bash install.sh "$@" 2>&1
}

# =============================================================================
# SECTION 1: Preflight Checks in Controlled Environment
# Validates: Requirements 1.1, 1.9
#
# These tests verify that the preflight module correctly detects failures
# and that the installer handles them according to continue-on-failure.
# =============================================================================

@test "preflight: module that fails does not stop other modules (continue-on-failure)" {
    # Simulate preflight as a failing module and ensure subsequent modules run
    _create_module "01" "preflight" 1
    _create_module "02" "kernel" 0
    _create_module "03" "base-packages" 0

    local output
    output="$(_run_installer || true)"

    # Preflight fails but others still run
    echo "$output" | grep -q "EXECUTED:preflight"
    echo "$output" | grep -q "EXECUTED:kernel"
    echo "$output" | grep -q "EXECUTED:base-packages"
}

@test "preflight: failed module is recorded in state.json" {
    _create_module "01" "preflight" 42

    _run_installer || true

    # State should show preflight as failed
    local status
    status="$(jq -r '.modules.preflight.status' "${HOME}/.local/share/hypr-setup/state.json")"
    [ "$status" = "failed" ]

    # Should record exit code
    local exit_code
    exit_code="$(jq -r '.modules.preflight.exit_code' "${HOME}/.local/share/hypr-setup/state.json")"
    [ "$exit_code" = "42" ]
}

@test "preflight: successful module is recorded as completed in state.json" {
    _create_module "01" "preflight" 0

    _run_installer

    local status
    status="$(jq -r '.modules.preflight.status' "${HOME}/.local/share/hypr-setup/state.json")"
    [ "$status" = "completed" ]
}

@test "preflight: multiple failures are all recorded without aborting (20 iterations)" {
    for ((iter = 1; iter <= 20; iter++)); do
        rm -f "${TEST_PROJECT_DIR}"/modules/*.sh
        echo '{}' > "${HOME}/.local/share/hypr-setup/state.json"

        # Create 5 modules, make first and third fail
        _create_module "01" "preflight" 1
        _create_module "02" "kernel" 0
        _create_module "03" "base-packages" 2
        _create_module "04" "config" 0
        _create_module "05" "finish" 0

        local output
        output="$(_run_installer || true)"

        # All 5 should execute
        echo "$output" | grep -q "EXECUTED:preflight"
        echo "$output" | grep -q "EXECUTED:kernel"
        echo "$output" | grep -q "EXECUTED:base-packages"
        echo "$output" | grep -q "EXECUTED:config"
        echo "$output" | grep -q "EXECUTED:finish"

        # State should record 2 failed, 3 completed
        local fail_count
        fail_count="$(jq '[.modules[] | select(.status == "failed")] | length' "${HOME}/.local/share/hypr-setup/state.json")"
        [ "$fail_count" -eq 2 ]

        local pass_count
        pass_count="$(jq '[.modules[] | select(.status == "completed")] | length' "${HOME}/.local/share/hypr-setup/state.json")"
        [ "$pass_count" -eq 3 ]
    done
}

# =============================================================================
# SECTION 2: Module Skip/Resume with State.json Manipulation
# Validates: Requirements 1.9, 20.3
# Property 19: Idempotent execution — completed modules are not re-executed
# =============================================================================

@test "skip/resume: modules marked completed in state.json are skipped" {
    _create_module "01" "preflight" 0
    _create_module "02" "kernel" 0
    _create_module "03" "base-packages" 0
    _create_module "04" "config" 0

    # Mark first two as completed
    _write_state '{
        "modules": {
            "preflight": {"status": "completed", "timestamp": "2024-01-15T10:30:00Z"},
            "kernel": {"status": "completed", "timestamp": "2024-01-15T10:31:00Z"}
        }
    }'

    local output
    output="$(_run_installer)"

    # Preflight and kernel should NOT execute
    ! echo "$output" | grep -q "EXECUTED:preflight"
    ! echo "$output" | grep -q "EXECUTED:kernel"

    # base-packages and config SHOULD execute
    echo "$output" | grep -q "EXECUTED:base-packages"
    echo "$output" | grep -q "EXECUTED:config"

    # Skipped modules should be noted
    echo "$output" | grep -q "already completed"
}

@test "skip/resume: --skip flag combined with state.json produces correct result" {
    _create_module "01" "preflight" 0
    _create_module "02" "kernel" 0
    _create_module "03" "base-packages" 0
    _create_module "04" "config" 0
    _create_module "05" "finish" 0

    # Mark preflight as completed (idempotent skip)
    _write_state '{
        "modules": {
            "preflight": {"status": "completed", "timestamp": "2024-01-15T10:30:00Z"}
        }
    }'

    # Also skip kernel via --skip flag
    local output
    output="$(_run_installer --skip "kernel")"

    # preflight: skipped via state.json
    ! echo "$output" | grep -q "EXECUTED:preflight"
    # kernel: skipped via --skip flag (not in plan)
    ! echo "$output" | grep -q "EXECUTED:kernel"
    # Remaining should execute
    echo "$output" | grep -q "EXECUTED:base-packages"
    echo "$output" | grep -q "EXECUTED:config"
    echo "$output" | grep -q "EXECUTED:finish"
}

@test "skip/resume: failed modules in state.json are re-executed on next run" {
    _create_module "01" "preflight" 0
    _create_module "02" "kernel" 0
    _create_module "03" "base-packages" 0

    # Mark kernel as failed — should be retried
    _write_state '{
        "modules": {
            "preflight": {"status": "completed", "timestamp": "2024-01-15T10:30:00Z"},
            "kernel": {"status": "failed", "error": "exit code 1", "timestamp": "2024-01-15T10:31:00Z"}
        }
    }'

    local output
    output="$(_run_installer)"

    # preflight: skipped (completed)
    ! echo "$output" | grep -q "EXECUTED:preflight"
    # kernel: re-executed (was failed, not completed)
    echo "$output" | grep -q "EXECUTED:kernel"
    # base-packages: executed (pending)
    echo "$output" | grep -q "EXECUTED:base-packages"
}

@test "skip/resume: randomized state.json manipulation (20 iterations)" {
    for ((iter = 1; iter <= 20; iter++)); do
        rm -f "${TEST_PROJECT_DIR}"/modules/*.sh

        # Create 4-6 modules
        local count=$(( (RANDOM % 3) + 4 ))
        local -a all_names=()
        for ((i = 1; i <= count; i++)); do
            local prefix
            prefix="$(printf '%02d' "$i")"
            local name="m${iter}x${i}"
            all_names+=("$name")
            _create_module "$prefix" "$name" 0
        done

        # Randomly mark some as completed
        local -a completed=()
        local -a pending=()
        local state_json='{"modules":{'
        local first=true
        for name in "${all_names[@]}"; do
            if (( RANDOM % 2 == 0 )); then
                completed+=("$name")
                if [[ "$first" == "true" ]]; then first=false; else state_json+=','; fi
                state_json+="\"${name}\":{\"status\":\"completed\",\"timestamp\":\"2024-01-01T00:00:00Z\"}"
            else
                pending+=("$name")
            fi
        done
        state_json+='}}'
        _write_state "$state_json"

        local output
        output="$(_run_installer)"

        # Completed modules should NOT execute
        for name in "${completed[@]}"; do
            if echo "$output" | grep -q "EXECUTED:${name}"; then
                echo "FAIL iter ${iter}: completed '${name}' was re-executed"
                return 1
            fi
        done

        # Pending modules SHOULD execute
        for name in "${pending[@]}"; do
            if ! echo "$output" | grep -q "EXECUTED:${name}"; then
                echo "FAIL iter ${iter}: pending '${name}' did not execute"
                return 1
            fi
        done
    done
}

@test "skip/resume: double run is fully idempotent — no module executes twice" {
    _create_module "01" "alpha" 0
    _create_module "02" "bravo" 0
    _create_module "03" "charlie" 0

    echo '{}' > "${HOME}/.local/share/hypr-setup/state.json"

    # First run: all execute
    local output1
    output1="$(_run_installer)"
    echo "$output1" | grep -q "EXECUTED:alpha"
    echo "$output1" | grep -q "EXECUTED:bravo"
    echo "$output1" | grep -q "EXECUTED:charlie"

    # Second run: none execute (idempotent)
    local output2
    output2="$(_run_installer)"
    ! echo "$output2" | grep -q "EXECUTED:alpha"
    ! echo "$output2" | grep -q "EXECUTED:bravo"
    ! echo "$output2" | grep -q "EXECUTED:charlie"

    # All should be noted as already completed
    local completed_count
    completed_count="$(echo "$output2" | grep -c "already completed")"
    [ "$completed_count" -eq 3 ]
}

# =============================================================================
# SECTION 3: Verification Suite Produces Valid JSON Report
# Validates: Requirements 18.8, 18.9
# =============================================================================

@test "verify: produces valid JSON report with empty modules" {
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

    # Run verify.sh from the real project root (it sources lib/common.sh)
    run bash "${PROJECT_ROOT}/scripts/verify.sh"

    local report="${HOME}/.local/share/hypr-setup/verification-report.json"
    [ -f "${report}" ]

    # Must be valid JSON
    run jq '.' "${report}"
    [ "$status" -eq 0 ]
}

@test "verify: JSON report has required top-level fields" {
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

    # Check version field
    local version
    version="$(jq -r '.version' "${report}")"
    [ "$version" = "1.0.0" ]

    # Check timestamp is valid ISO 8601
    local timestamp
    timestamp="$(jq -r '.timestamp' "${report}")"
    [[ "$timestamp" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]]

    # Check results array exists
    local results_type
    results_type="$(jq -r '.results | type' "${report}")"
    [ "$results_type" = "array" ]

    # Check summary object exists with all fields
    run jq -e '.summary.pass' "${report}"
    [ "$status" -eq 0 ]
    run jq -e '.summary.fail' "${report}"
    [ "$status" -eq 0 ]
    run jq -e '.summary.skipped' "${report}"
    [ "$status" -eq 0 ]
}

@test "verify: summary counts match results array entries" {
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

    # Count actual statuses in results array
    local actual_pass actual_fail actual_skip
    actual_pass="$(jq '[.results[] | select(.status == "pass")] | length' "${report}")"
    actual_fail="$(jq '[.results[] | select(.status == "fail")] | length' "${report}")"
    actual_skip="$(jq '[.results[] | select(.status == "skipped")] | length' "${report}")"

    # Get summary counts
    local sum_pass sum_fail sum_skip
    sum_pass="$(jq '.summary.pass' "${report}")"
    sum_fail="$(jq '.summary.fail' "${report}")"
    sum_skip="$(jq '.summary.skipped' "${report}")"

    # They must match
    [ "$actual_pass" -eq "$sum_pass" ]
    [ "$actual_fail" -eq "$sum_fail" ]
    [ "$actual_skip" -eq "$sum_skip" ]
}

@test "verify: each result entry has component and valid status" {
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
            "base-packages": {"status": "completed", "timestamp": "2024-01-15T10:30:00Z"},
            "dev": {"status": "completed", "timestamp": "2024-01-15T10:31:00Z"},
            "theme-engine": {"status": "completed", "timestamp": "2024-01-15T10:32:00Z"},
            "touchscreen": {"status": "completed", "timestamp": "2024-01-15T10:33:00Z"},
            "optimization": {"status": "completed", "timestamp": "2024-01-15T10:34:00Z"},
            "security": {"status": "completed", "timestamp": "2024-01-15T10:35:00Z"}
        }
    }'

    bash "${PROJECT_ROOT}/scripts/verify.sh" 2>/dev/null || true

    local report="${HOME}/.local/share/hypr-setup/verification-report.json"

    # Every entry must have a component field
    local missing_component
    missing_component="$(jq '[.results[] | select(.component == null or .component == "")] | length' "${report}")"
    [ "$missing_component" -eq 0 ]

    # Every entry must have a valid status
    local invalid_status
    invalid_status="$(jq '[.results[] | select(.status != "pass" and .status != "fail" and .status != "skipped")] | length' "${report}")"
    [ "$invalid_status" -eq 0 ]
}

@test "verify: skipped entries have reason, failed entries have remediation" {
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
            "base-packages": {"status": "completed", "timestamp": "2024-01-15T10:30:00Z"},
            "touchscreen": {"status": "completed", "timestamp": "2024-01-15T10:33:00Z"}
        }
    }'

    bash "${PROJECT_ROOT}/scripts/verify.sh" 2>/dev/null || true

    local report="${HOME}/.local/share/hypr-setup/verification-report.json"

    # All skipped entries must have a reason
    local skipped_no_reason
    skipped_no_reason="$(jq '[.results[] | select(.status == "skipped" and (.reason == null or .reason == ""))] | length' "${report}")"
    [ "$skipped_no_reason" -eq 0 ]

    # All failed entries must have remediation
    local failed_no_remediation
    failed_no_remediation="$(jq '[.results[] | select(.status == "fail" and (.remediation == null or .remediation == ""))] | length' "${report}")"
    [ "$failed_no_remediation" -eq 0 ]
}

@test "verify: report file path is correct" {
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

    # Report should be at the expected path
    local expected="${HOME}/.local/share/hypr-setup/verification-report.json"
    [ -f "$expected" ]

    # File should be non-empty
    [ -s "$expected" ]
}

@test "verify: terminal output shows report card symbols" {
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

    # Should contain at least one of the report card symbols
    [[ "$output" == *"✓"* ]] || [[ "$output" == *"✗"* ]] || [[ "$output" == *"⊘"* ]]
}

@test "verify: multiple state configurations produce consistent reports (20 iterations)" {
    local -a module_options=("base-packages" "dev" "theme-engine" "touchscreen" "optimization" "security")

    for ((iter = 1; iter <= 20; iter++)); do
        # Randomly select which modules are "completed"
        local state_json='{"version":"1.0.0","hardware":{"cpu_arch":"x86_64","gpu_model":"Intel HD Graphics 4400","disk_free_gb":120,"has_touchscreen":false,"has_camera":false,"model":"HP EliteBook 840 G1"},"modules":{'
        local first=true
        for mod in "${module_options[@]}"; do
            if (( RANDOM % 2 == 0 )); then
                if [[ "$first" == "true" ]]; then first=false; else state_json+=','; fi
                state_json+="\"${mod}\":{\"status\":\"completed\",\"timestamp\":\"2024-01-15T10:30:00Z\"}"
            fi
        done
        state_json+='}}'
        _write_state "$state_json"

        bash "${PROJECT_ROOT}/scripts/verify.sh" 2>/dev/null || true

        local report="${HOME}/.local/share/hypr-setup/verification-report.json"

        # Must be valid JSON
        run jq '.' "${report}"
        if [ "$status" -ne 0 ]; then
            echo "FAIL iter ${iter}: invalid JSON in report"
            return 1
        fi

        # Summary counts must add up to results length
        local total_results sum_total
        total_results="$(jq '.results | length' "${report}")"
        sum_total="$(jq '.summary.pass + .summary.fail + .summary.skipped' "${report}")"

        if [ "$total_results" -ne "$sum_total" ]; then
            echo "FAIL iter ${iter}: results length (${total_results}) != summary total (${sum_total})"
            return 1
        fi
    done
}
