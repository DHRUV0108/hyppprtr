#!/usr/bin/env bats
# =============================================================================
# Property-Based Tests: Installer CLI and Orchestrator
# Tests: install.sh argument parsing, module discovery, execution order,
#        filtering, continue-on-failure, idempotent resume, summary reporting
#
# Validates: Requirements 1.1, 1.2, 1.3, 1.9, 1.10, 1.11, 20.3, 20.5
# =============================================================================

# --- Test Setup ---

setup() {
    # Create a temporary project root for each test
    TEST_DIR="$(mktemp -d)"
    export TEST_PROJECT_DIR="${TEST_DIR}/project"
    mkdir -p "${TEST_PROJECT_DIR}"/{lib,modules,assets}

    # Copy real lib files
    REAL_PROJECT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"
    cp "${REAL_PROJECT}/lib/colors.sh" "${TEST_PROJECT_DIR}/lib/"
    cp "${REAL_PROJECT}/lib/common.sh" "${TEST_PROJECT_DIR}/lib/"

    # Create a minimal hardware.sh stub that doesn't need actual hardware
    cat > "${TEST_PROJECT_DIR}/lib/hardware.sh" << 'EOF'
#!/bin/bash
[[ -n "${_HARDWARE_SH_LOADED:-}" ]] && return 0
_HARDWARE_SH_LOADED=1
HARDWARE_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${HARDWARE_LIB_DIR}/common.sh"
detect_disk_free() { echo "100"; }
detect_hardware() { log_info "Hardware detection stubbed"; }
EOF

    # Create a minimal banner
    echo "TEST BANNER" > "${TEST_PROJECT_DIR}/assets/banner.txt"

    # Override HOME to isolate state.json
    export REAL_HOME="${HOME}"
    export HOME="${TEST_DIR}/fakehome"
    mkdir -p "${HOME}/.local/share/hypr-setup"

    # Copy install.sh
    cp "${REAL_PROJECT}/install.sh" "${TEST_PROJECT_DIR}/install.sh"
    chmod +x "${TEST_PROJECT_DIR}/install.sh"

    # Patch install.sh to skip the disk space confirmation prompt (non-interactive)
    sed -i 's/read -r response/response="y"/' "${TEST_PROJECT_DIR}/install.sh"
}

teardown() {
    # Clean up temp directories
    rm -rf "${TEST_DIR}"
    export HOME="${REAL_HOME}"
}

# --- Helper Functions ---

# Create a module that succeeds (exits 0) and prints its name
create_success_module() {
    local prefix="$1"
    local name="$2"
    cat > "${TEST_PROJECT_DIR}/modules/${prefix}-${name}.sh" << EOF
#!/bin/bash
echo "EXECUTED:${name}"
exit 0
EOF
    chmod +x "${TEST_PROJECT_DIR}/modules/${prefix}-${name}.sh"
}

# Create a module that fails (exits with given code) and prints its name
create_failing_module() {
    local prefix="$1"
    local name="$2"
    local exit_code="${3:-1}"
    cat > "${TEST_PROJECT_DIR}/modules/${prefix}-${name}.sh" << EOF
#!/bin/bash
echo "EXECUTED:${name}"
exit ${exit_code}
EOF
    chmod +x "${TEST_PROJECT_DIR}/modules/${prefix}-${name}.sh"
}

# Generate N random modules with numeric prefixes (sorted)
generate_random_modules() {
    local count="$1"
    local -a names=()
    for ((i = 1; i <= count; i++)); do
        local prefix
        prefix="$(printf '%02d' "$i")"
        local name="mod-${RANDOM}-${i}"
        names+=("$name")
        create_success_module "$prefix" "$name"
    done
    echo "${names[*]}"
}

# Pick random subset of array elements
random_subset() {
    local -a arr=("$@")
    local -a result=()
    for elem in "${arr[@]}"; do
        if (( RANDOM % 2 == 0 )); then
            result+=("$elem")
        fi
    done
    # Ensure at least one element if input non-empty
    if [[ ${#result[@]} -eq 0 && ${#arr[@]} -gt 0 ]]; then
        result+=("${arr[0]}")
    fi
    echo "${result[*]}"
}

# Run install.sh from the test project directory
run_installer() {
    cd "${TEST_PROJECT_DIR}" && bash install.sh "$@" 2>&1
}

# =============================================================================
# Property 1: Module Execution Order
# Validates: Requirement 1.1
# For any list of modules, execution follows numeric-prefix ordering.
# =============================================================================

# **Validates: Requirements 1.1**
@test "Property 1: modules execute in numeric-prefix order (fixed example)" {
    create_success_module "03" "charlie"
    create_success_module "01" "alpha"
    create_success_module "05" "echo"
    create_success_module "02" "bravo"
    create_success_module "04" "delta"

    local output
    output="$(run_installer)"

    # Extract execution order from output
    local -a executed=()
    while IFS= read -r line; do
        if [[ "$line" == *"EXECUTED:"* ]]; then
            local name="${line##*EXECUTED:}"
            executed+=("$name")
        fi
    done <<< "$output"

    # Verify alphabetical numeric prefix order: alpha, bravo, charlie, delta, echo
    [[ "${executed[0]}" == "alpha" ]]
    [[ "${executed[1]}" == "bravo" ]]
    [[ "${executed[2]}" == "charlie" ]]
    [[ "${executed[3]}" == "delta" ]]
    [[ "${executed[4]}" == "echo" ]]
}

# **Validates: Requirements 1.1**
@test "Property 1: modules execute in numeric-prefix order (randomized, 100 iterations)" {
    for ((iter = 1; iter <= 100; iter++)); do
        # Clean modules directory
        rm -f "${TEST_PROJECT_DIR}"/modules/*.sh

        # Generate 3-8 random modules with sequential prefixes
        local count=$(( (RANDOM % 6) + 3 ))
        local -a expected_order=()
        for ((i = 1; i <= count; i++)); do
            local prefix
            prefix="$(printf '%02d' "$i")"
            local name="m${iter}x${i}"
            expected_order+=("$name")
            create_success_module "$prefix" "$name"
        done

        # Reset state
        echo '{}' > "${HOME}/.local/share/hypr-setup/state.json"

        local output
        output="$(run_installer)"

        # Extract execution order
        local -a executed=()
        while IFS= read -r line; do
            if [[ "$line" == *"EXECUTED:"* ]]; then
                local name="${line##*EXECUTED:}"
                executed+=("$name")
            fi
        done <<< "$output"

        # Verify order matches expected (by prefix sort)
        for ((i = 0; i < count; i++)); do
            if [[ "${executed[$i]}" != "${expected_order[$i]}" ]]; then
                echo "FAIL iteration ${iter}: expected '${expected_order[$i]}' at position $i, got '${executed[$i]:-<empty>}'"
                return 1
            fi
        done
    done
}

# =============================================================================
# Property 2: Module Filtering Correctness
# Validates: Requirement 1.2
# --skip produces M \ S (all modules minus skipped)
# --only produces O (exactly the listed modules, in discovery order)
# =============================================================================

# **Validates: Requirements 1.2**
@test "Property 2: --skip removes specified modules from plan (fixed)" {
    create_success_module "01" "alpha"
    create_success_module "02" "bravo"
    create_success_module "03" "charlie"
    create_success_module "04" "delta"

    local output
    output="$(run_installer --skip "bravo,delta")"

    # alpha and charlie should execute; bravo and delta should NOT
    echo "$output" | grep -q "EXECUTED:alpha"
    echo "$output" | grep -q "EXECUTED:charlie"
    ! echo "$output" | grep -q "EXECUTED:bravo"
    ! echo "$output" | grep -q "EXECUTED:delta"
}

# **Validates: Requirements 1.2**
@test "Property 2: --only selects exactly the specified modules (fixed)" {
    create_success_module "01" "alpha"
    create_success_module "02" "bravo"
    create_success_module "03" "charlie"
    create_success_module "04" "delta"

    local output
    output="$(run_installer --only "bravo,charlie")"

    # Only bravo and charlie should execute
    echo "$output" | grep -q "EXECUTED:bravo"
    echo "$output" | grep -q "EXECUTED:charlie"
    ! echo "$output" | grep -q "EXECUTED:alpha"
    ! echo "$output" | grep -q "EXECUTED:delta"
}

# **Validates: Requirements 1.2**
@test "Property 2: --skip correctness (randomized, 100 iterations)" {
    for ((iter = 1; iter <= 100; iter++)); do
        rm -f "${TEST_PROJECT_DIR}"/modules/*.sh

        # Create 4-7 modules
        local count=$(( (RANDOM % 4) + 4 ))
        local -a all_names=()
        for ((i = 1; i <= count; i++)); do
            local prefix
            prefix="$(printf '%02d' "$i")"
            local name="s${iter}m${i}"
            all_names+=("$name")
            create_success_module "$prefix" "$name"
        done

        # Pick random subset to skip (at least 1, at most count-1)
        local skip_count=$(( (RANDOM % (count - 1)) + 1 ))
        local -a skip_names=()
        local -a shuffled=()
        # Shuffle array
        mapfile -t shuffled < <(printf '%s\n' "${all_names[@]}" | shuf)
        for ((i = 0; i < skip_count; i++)); do
            skip_names+=("${shuffled[$i]}")
        done

        local skip_csv
        skip_csv="$(IFS=','; echo "${skip_names[*]}")"

        # Reset state
        echo '{}' > "${HOME}/.local/share/hypr-setup/state.json"

        local output
        output="$(run_installer --skip "$skip_csv")"

        # Verify: skipped modules should NOT appear in EXECUTED lines
        for name in "${skip_names[@]}"; do
            if echo "$output" | grep -q "EXECUTED:${name}"; then
                echo "FAIL iteration ${iter}: '${name}' was in skip list but still executed"
                return 1
            fi
        done

        # Verify: non-skipped modules SHOULD appear in EXECUTED lines
        for name in "${all_names[@]}"; do
            local is_skipped=false
            for s in "${skip_names[@]}"; do
                [[ "$name" == "$s" ]] && is_skipped=true && break
            done
            if [[ "$is_skipped" == "false" ]]; then
                if ! echo "$output" | grep -q "EXECUTED:${name}"; then
                    echo "FAIL iteration ${iter}: '${name}' was NOT in skip list but did not execute"
                    return 1
                fi
            fi
        done
    done
}

# **Validates: Requirements 1.2**
@test "Property 2: --only correctness (randomized, 100 iterations)" {
    for ((iter = 1; iter <= 100; iter++)); do
        rm -f "${TEST_PROJECT_DIR}"/modules/*.sh

        # Create 4-7 modules
        local count=$(( (RANDOM % 4) + 4 ))
        local -a all_names=()
        for ((i = 1; i <= count; i++)); do
            local prefix
            prefix="$(printf '%02d' "$i")"
            local name="o${iter}m${i}"
            all_names+=("$name")
            create_success_module "$prefix" "$name"
        done

        # Pick random subset to include (at least 1)
        local only_count=$(( (RANDOM % count) + 1 ))
        local -a only_names=()
        local -a shuffled=()
        mapfile -t shuffled < <(printf '%s\n' "${all_names[@]}" | shuf)
        for ((i = 0; i < only_count; i++)); do
            only_names+=("${shuffled[$i]}")
        done

        local only_csv
        only_csv="$(IFS=','; echo "${only_names[*]}")"

        # Reset state
        echo '{}' > "${HOME}/.local/share/hypr-setup/state.json"

        local output
        output="$(run_installer --only "$only_csv")"

        # Verify: only listed modules should execute
        for name in "${only_names[@]}"; do
            if ! echo "$output" | grep -q "EXECUTED:${name}"; then
                echo "FAIL iteration ${iter}: '${name}' was in only list but did not execute"
                return 1
            fi
        done

        # Verify: non-listed modules should NOT execute
        for name in "${all_names[@]}"; do
            local is_only=false
            for o in "${only_names[@]}"; do
                [[ "$name" == "$o" ]] && is_only=true && break
            done
            if [[ "$is_only" == "false" ]]; then
                if echo "$output" | grep -q "EXECUTED:${name}"; then
                    echo "FAIL iteration ${iter}: '${name}' was NOT in only list but executed"
                    return 1
                fi
            fi
        done
    done
}

# **Validates: Requirements 1.3**
@test "Property 2: --skip and --only are mutually exclusive" {
    create_success_module "01" "alpha"
    create_success_module "02" "bravo"

    run bash "${TEST_PROJECT_DIR}/install.sh" --skip "alpha" --only "bravo" 2>&1
    [[ "$status" -ne 0 ]]
    echo "$output" | grep -qi "mutually exclusive"
}

# =============================================================================
# Property 5: Continue-On-Failure Resilience
# Validates: Requirement 1.9
# All modules in plan execute regardless of individual failures.
# =============================================================================

# **Validates: Requirements 1.9**
@test "Property 5: all modules execute even when some fail (fixed)" {
    create_success_module "01" "alpha"
    create_failing_module "02" "bravo" 1
    create_success_module "03" "charlie"
    create_failing_module "04" "delta" 2
    create_success_module "05" "echo"

    local output
    output="$(run_installer || true)"

    # All 5 modules should have executed
    echo "$output" | grep -q "EXECUTED:alpha"
    echo "$output" | grep -q "EXECUTED:bravo"
    echo "$output" | grep -q "EXECUTED:charlie"
    echo "$output" | grep -q "EXECUTED:delta"
    echo "$output" | grep -q "EXECUTED:echo"
}

# **Validates: Requirements 1.9**
@test "Property 5: continue-on-failure (randomized, 100 iterations)" {
    for ((iter = 1; iter <= 100; iter++)); do
        rm -f "${TEST_PROJECT_DIR}"/modules/*.sh

        # Create 3-6 modules, randomly making some fail
        local count=$(( (RANDOM % 4) + 3 ))
        local -a all_names=()
        for ((i = 1; i <= count; i++)); do
            local prefix
            prefix="$(printf '%02d' "$i")"
            local name="f${iter}m${i}"
            all_names+=("$name")
            if (( RANDOM % 3 == 0 )); then
                create_failing_module "$prefix" "$name" "$(( (RANDOM % 5) + 1 ))"
            else
                create_success_module "$prefix" "$name"
            fi
        done

        # Reset state
        echo '{}' > "${HOME}/.local/share/hypr-setup/state.json"

        local output
        output="$(run_installer || true)"

        # ALL modules should have been executed (EXECUTED: line present)
        for name in "${all_names[@]}"; do
            if ! echo "$output" | grep -q "EXECUTED:${name}"; then
                echo "FAIL iteration ${iter}: '${name}' was not executed despite continue-on-failure"
                return 1
            fi
        done
    done
}

# =============================================================================
# Property 6: Invalid Module Name Rejection
# Validates: Requirement 1.10
# Invalid names in --skip/--only cause immediate abort with error listing names.
# =============================================================================

# **Validates: Requirements 1.10**
@test "Property 6: invalid module in --skip aborts with error (fixed)" {
    create_success_module "01" "alpha"
    create_success_module "02" "bravo"

    run bash "${TEST_PROJECT_DIR}/install.sh" --skip "nonexistent" 2>&1
    [[ "$status" -ne 0 ]]
    echo "$output" | grep -q "nonexistent"
    # No module should have executed
    ! echo "$output" | grep -q "EXECUTED:"
}

# **Validates: Requirements 1.10**
@test "Property 6: invalid module in --only aborts with error (fixed)" {
    create_success_module "01" "alpha"
    create_success_module "02" "bravo"

    run bash "${TEST_PROJECT_DIR}/install.sh" --only "fakename" 2>&1
    [[ "$status" -ne 0 ]]
    echo "$output" | grep -q "fakename"
    ! echo "$output" | grep -q "EXECUTED:"
}

# **Validates: Requirements 1.10**
@test "Property 6: invalid module name rejection (randomized, 100 iterations)" {
    for ((iter = 1; iter <= 100; iter++)); do
        rm -f "${TEST_PROJECT_DIR}"/modules/*.sh

        # Create 2-4 valid modules
        local count=$(( (RANDOM % 3) + 2 ))
        local -a valid_names=()
        for ((i = 1; i <= count; i++)); do
            local prefix
            prefix="$(printf '%02d' "$i")"
            local name="v${iter}m${i}"
            valid_names+=("$name")
            create_success_module "$prefix" "$name"
        done

        # Generate a random invalid name (guaranteed not in valid set)
        local invalid="INVALID_${RANDOM}_${iter}"

        # Reset state
        echo '{}' > "${HOME}/.local/share/hypr-setup/state.json"

        # Test with --skip
        run bash "${TEST_PROJECT_DIR}/install.sh" --skip "${invalid}" 2>&1
        if [[ "$status" -eq 0 ]]; then
            echo "FAIL iteration ${iter} (--skip): expected non-zero exit for invalid name '${invalid}'"
            return 1
        fi
        if ! echo "$output" | grep -q "${invalid}"; then
            echo "FAIL iteration ${iter} (--skip): error output should contain invalid name '${invalid}'"
            return 1
        fi

        # Test with --only
        run bash "${TEST_PROJECT_DIR}/install.sh" --only "${invalid}" 2>&1
        if [[ "$status" -eq 0 ]]; then
            echo "FAIL iteration ${iter} (--only): expected non-zero exit for invalid name '${invalid}'"
            return 1
        fi
        if ! echo "$output" | grep -q "${invalid}"; then
            echo "FAIL iteration ${iter} (--only): error output should contain invalid name '${invalid}'"
            return 1
        fi
    done
}

# =============================================================================
# Property 7: Summary Report Accuracy
# Validates: Requirement 1.11
# succeeded + failed + skipped = total modules in plan
# =============================================================================

# **Validates: Requirements 1.11**
@test "Property 7: summary counts are accurate (fixed)" {
    create_success_module "01" "alpha"
    create_failing_module "02" "bravo" 1
    create_success_module "03" "charlie"

    local output
    output="$(run_installer || true)"

    # Should show 2 succeeded, 1 failed
    echo "$output" | grep -q "Succeeded.*2"  || echo "$output" | grep -q "2 succeeded"
    echo "$output" | grep -q "Failed.*1"     || echo "$output" | grep -q "1 failed"
}

# **Validates: Requirements 1.11**
@test "Property 7: summary report accuracy (randomized, 100 iterations)" {
    for ((iter = 1; iter <= 100; iter++)); do
        rm -f "${TEST_PROJECT_DIR}"/modules/*.sh

        # Create 3-6 modules with random outcomes
        local count=$(( (RANDOM % 4) + 3 ))
        local expected_succeed=0
        local expected_fail=0
        for ((i = 1; i <= count; i++)); do
            local prefix
            prefix="$(printf '%02d' "$i")"
            local name="r${iter}m${i}"
            if (( RANDOM % 3 == 0 )); then
                create_failing_module "$prefix" "$name" 1
                ((expected_fail++))
            else
                create_success_module "$prefix" "$name"
                ((expected_succeed++))
            fi
        done

        # Reset state
        echo '{}' > "${HOME}/.local/share/hypr-setup/state.json"

        local output
        output="$(run_installer || true)"

        # Parse summary: look for "N succeeded, M failed, K skipped"
        local summary_line
        summary_line="$(echo "$output" | grep -oP '\d+ succeeded, \d+ failed, \d+ skipped' | tail -1)"

        if [[ -z "$summary_line" ]]; then
            echo "FAIL iteration ${iter}: no summary line found"
            return 1
        fi

        local actual_succeed actual_fail actual_skipped
        actual_succeed="$(echo "$summary_line" | grep -oP '^\d+')"
        actual_fail="$(echo "$summary_line" | grep -oP '\d+ failed' | grep -oP '^\d+')"
        actual_skipped="$(echo "$summary_line" | grep -oP '\d+ skipped' | grep -oP '^\d+')"

        # Verify: succeeded + failed + skipped = total plan size
        local total_reported=$(( actual_succeed + actual_fail + actual_skipped ))
        if [[ "$total_reported" -ne "$count" ]]; then
            echo "FAIL iteration ${iter}: ${actual_succeed}+${actual_fail}+${actual_skipped}=${total_reported} != ${count} (total plan)"
            return 1
        fi

        # Verify individual counts match expectations
        if [[ "$actual_succeed" -ne "$expected_succeed" ]]; then
            echo "FAIL iteration ${iter}: expected ${expected_succeed} succeeded, got ${actual_succeed}"
            return 1
        fi
        if [[ "$actual_fail" -ne "$expected_fail" ]]; then
            echo "FAIL iteration ${iter}: expected ${expected_fail} failed, got ${actual_fail}"
            return 1
        fi
    done
}

# =============================================================================
# Property 19: Idempotent Execution
# Validates: Requirements 20.3, 20.5
# Modules marked "completed" in state.json are skipped; non-completed are executed.
# =============================================================================

# **Validates: Requirements 20.3, 20.5**
@test "Property 19: completed modules are skipped on re-run (fixed)" {
    create_success_module "01" "alpha"
    create_success_module "02" "bravo"
    create_success_module "03" "charlie"

    # Pre-mark alpha as completed in state.json
    cat > "${HOME}/.local/share/hypr-setup/state.json" << 'EOF'
{
    "modules": {
        "alpha": { "status": "completed", "timestamp": "2024-01-01T00:00:00Z" }
    }
}
EOF

    local output
    output="$(run_installer)"

    # alpha should NOT execute (already completed)
    ! echo "$output" | grep -q "EXECUTED:alpha"
    # bravo and charlie should execute
    echo "$output" | grep -q "EXECUTED:bravo"
    echo "$output" | grep -q "EXECUTED:charlie"
    # alpha should show as skipped (idempotent)
    echo "$output" | grep -q "already completed"
}

# **Validates: Requirements 20.3, 20.5**
@test "Property 19: idempotent execution (randomized, 100 iterations)" {
    for ((iter = 1; iter <= 100; iter++)); do
        rm -f "${TEST_PROJECT_DIR}"/modules/*.sh

        # Create 3-6 modules
        local count=$(( (RANDOM % 4) + 3 ))
        local -a all_names=()
        for ((i = 1; i <= count; i++)); do
            local prefix
            prefix="$(printf '%02d' "$i")"
            local name="i${iter}m${i}"
            all_names+=("$name")
            create_success_module "$prefix" "$name"
        done

        # Randomly mark some modules as already completed
        local -a completed=()
        local -a pending=()
        local state_json='{"modules":{'
        local first=true
        for name in "${all_names[@]}"; do
            if (( RANDOM % 2 == 0 )); then
                completed+=("$name")
                if [[ "$first" == "true" ]]; then
                    first=false
                else
                    state_json+=','
                fi
                state_json+="\"${name}\":{\"status\":\"completed\",\"timestamp\":\"2024-01-01T00:00:00Z\"}"
            else
                pending+=("$name")
            fi
        done
        state_json+='}}'

        echo "$state_json" > "${HOME}/.local/share/hypr-setup/state.json"

        local output
        output="$(run_installer)"

        # Completed modules should NOT be executed again
        for name in "${completed[@]}"; do
            if echo "$output" | grep -q "EXECUTED:${name}"; then
                echo "FAIL iteration ${iter}: completed module '${name}' was re-executed"
                return 1
            fi
        done

        # Pending modules SHOULD be executed
        for name in "${pending[@]}"; do
            if ! echo "$output" | grep -q "EXECUTED:${name}"; then
                echo "FAIL iteration ${iter}: pending module '${name}' was not executed"
                return 1
            fi
        done
    done
}

# **Validates: Requirements 20.3, 20.5**
@test "Property 19: running twice produces same result (full idempotency)" {
    create_success_module "01" "alpha"
    create_success_module "02" "bravo"
    create_success_module "03" "charlie"

    # Reset state
    echo '{}' > "${HOME}/.local/share/hypr-setup/state.json"

    # First run — all should execute
    local output1
    output1="$(run_installer)"
    echo "$output1" | grep -q "EXECUTED:alpha"
    echo "$output1" | grep -q "EXECUTED:bravo"
    echo "$output1" | grep -q "EXECUTED:charlie"

    # Second run — none should execute (all marked completed)
    local output2
    output2="$(run_installer)"
    ! echo "$output2" | grep -q "EXECUTED:alpha"
    ! echo "$output2" | grep -q "EXECUTED:bravo"
    ! echo "$output2" | grep -q "EXECUTED:charlie"

    # All should show as "already completed"
    echo "$output2" | grep -c "already completed" | grep -q "3"
}

# =============================================================================
# Additional edge cases
# =============================================================================

# **Validates: Requirements 1.2**
@test "Property 2: --only preserves discovery order, not flag order" {
    create_success_module "01" "alpha"
    create_success_module "02" "bravo"
    create_success_module "03" "charlie"
    create_success_module "04" "delta"

    # Pass in reverse order — should still execute in numeric-prefix order
    local output
    output="$(run_installer --only "delta,bravo")"

    local -a executed=()
    while IFS= read -r line; do
        if [[ "$line" == *"EXECUTED:"* ]]; then
            local name="${line##*EXECUTED:}"
            executed+=("$name")
        fi
    done <<< "$output"

    # bravo (02) should execute before delta (04)
    [[ "${executed[0]}" == "bravo" ]]
    [[ "${executed[1]}" == "delta" ]]
}

# **Validates: Requirements 1.10**
@test "Property 6: mix of valid and invalid names still aborts" {
    create_success_module "01" "alpha"
    create_success_module "02" "bravo"

    run bash "${TEST_PROJECT_DIR}/install.sh" --skip "alpha,nonexistent" 2>&1
    [[ "$status" -ne 0 ]]
    echo "$output" | grep -q "nonexistent"
    ! echo "$output" | grep -q "EXECUTED:"
}

# **Validates: Requirements 1.9, 1.11**
@test "Property 5+7: failed modules appear in summary with correct count" {
    create_success_module "01" "alpha"
    create_failing_module "02" "bravo" 1
    create_failing_module "03" "charlie" 2
    create_success_module "04" "delta"

    local output
    output="$(run_installer || true)"

    # All executed
    echo "$output" | grep -q "EXECUTED:alpha"
    echo "$output" | grep -q "EXECUTED:bravo"
    echo "$output" | grep -q "EXECUTED:charlie"
    echo "$output" | grep -q "EXECUTED:delta"

    # Summary: 2 succeeded, 2 failed
    echo "$output" | grep -q "2 succeeded, 2 failed"
}
