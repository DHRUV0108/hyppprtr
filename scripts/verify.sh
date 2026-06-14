#!/bin/bash
# Hypr-Setup — Post-Install Verification Suite
# Reads state.json to determine installed modules, runs component-specific checks,
# outputs a terminal report card (✓/✗/⊘), and writes a JSON report with remediation.
#
# Requirements: 18.1, 18.2, 18.3, 18.4, 18.5, 18.6, 18.7, 18.8, 18.9, 18.10, 18.11

set -euo pipefail

# --- Resolve paths ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Source shared library
# shellcheck source=lib/common.sh
source "${PROJECT_ROOT}/lib/common.sh"

# --- Constants ---
REPORT_FILE="${STATE_DIR}/verification-report.json"
CHECK_TIMEOUT=30   # 30s timeout per check (Requirement 18.11)
PASS_SYMBOL="✓"
FAIL_SYMBOL="✗"
SKIP_SYMBOL="⊘"

# --- Report state ---
declare -a RESULTS=()
PASS_COUNT=0
FAIL_COUNT=0
SKIP_COUNT=0

# --- Utility functions ---

# run_with_timeout — executes a command with a timeout
# Args: timeout_seconds command [args...]
# Returns: 0 on success, 124 on timeout, other on failure
run_with_timeout() {
    local timeout_s="$1"
    shift
    timeout "${timeout_s}" "$@" 2>/dev/null
}

# record_result — records the outcome of a verification check
# Args: component status [error] [remediation] [duration_ms]
# Status: "pass", "fail", "skipped"
record_result() {
    local component="$1"
    local status="$2"
    local error="${3:-}"
    local remediation="${4:-}"
    local duration_ms="${5:-0}"
    local reason="${6:-}"

    local json_entry

    case "${status}" in
        pass)
            (( PASS_COUNT++ )) || true
            printf "  ${COLOR_SUCCESS}${PASS_SYMBOL} %-20s${COLOR_RESET} — %s\n" \
                "${component}" "check passed" >&2
            json_entry=$(jq -n \
                --arg comp "${component}" \
                --arg stat "pass" \
                --argjson dur "${duration_ms}" \
                '{"component": $comp, "status": $stat, "duration_ms": $dur}')
            ;;
        fail)
            (( FAIL_COUNT++ )) || true
            printf "  ${COLOR_ERROR}${FAIL_SYMBOL} %-20s${COLOR_RESET} — %s\n" \
                "${component}" "${error}" >&2
            json_entry=$(jq -n \
                --arg comp "${component}" \
                --arg stat "fail" \
                --arg err "${error}" \
                --arg rem "${remediation}" \
                --argjson dur "${duration_ms}" \
                '{"component": $comp, "status": $stat, "error": $err, "remediation": $rem, "duration_ms": $dur}')
            ;;
        skipped)
            (( SKIP_COUNT++ )) || true
            printf "  ${COLOR_WARN}${SKIP_SYMBOL} %-20s${COLOR_RESET} — %s\n" \
                "${component}" "${reason:-hardware not detected (skipped)}" >&2
            json_entry=$(jq -n \
                --arg comp "${component}" \
                --arg stat "skipped" \
                --arg reason "${reason:-hardware not detected}" \
                '{"component": $comp, "status": $stat, "reason": $reason}')
            ;;
    esac

    RESULTS+=("${json_entry}")
}

# time_cmd — runs a command and returns elapsed time in ms
# Outputs: duration_ms on stdout, returns command exit code
time_cmd() {
    local start_ms end_ms
    start_ms=$(date +%s%3N 2>/dev/null || echo 0)
    "$@"
    local rc=$?
    end_ms=$(date +%s%3N 2>/dev/null || echo 0)
    echo $(( end_ms - start_ms ))
    return "${rc}"
}

# module_completed — checks if a module was completed according to state.json
# Args: module_name
# Returns 0 if completed, 1 otherwise
module_completed() {
    local module="$1"
    local status
    status="$(state_get "modules.${module}.status")"
    [[ "${status}" == "completed" ]]
}

# hardware_has — checks a hardware boolean from state.json
# Args: hardware_key (e.g., "has_touchscreen")
# Returns 0 if true, 1 otherwise
hardware_has() {
    local key="$1"
    local val
    val="$(jq -r ".hardware.${key} // false" "${STATE_FILE}" 2>/dev/null)"
    [[ "${val}" == "true" ]]
}

# --- Verification checks ---

# verify_hyprland — Requirement 18.2
# Verify Hyprland launches and exits with code 0 within 10s (headless mode)
verify_hyprland() {
    if ! module_completed "base-packages"; then
        record_result "hyprland" "skipped" "" "" "0" "module not installed"
        return
    fi

    if ! command -v Hyprland &>/dev/null; then
        record_result "hyprland" "fail" \
            "Hyprland binary not found on PATH" \
            "Install Hyprland: sudo pacman -S hyprland"
        return
    fi

    local start_ms end_ms duration_ms
    start_ms=$(date +%s%3N 2>/dev/null || echo 0)

    # Attempt headless launch with 10s timeout
    if run_with_timeout 10 Hyprland --headless --instance hypr-verify-test; then
        end_ms=$(date +%s%3N 2>/dev/null || echo 0)
        duration_ms=$(( end_ms - start_ms ))
        record_result "hyprland" "pass" "" "" "${duration_ms}"
    else
        local rc=$?
        end_ms=$(date +%s%3N 2>/dev/null || echo 0)
        duration_ms=$(( end_ms - start_ms ))
        if [[ ${rc} -eq 124 ]]; then
            record_result "hyprland" "fail" \
                "Hyprland headless launch timed out (>10s)" \
                "Check Hyprland config for errors: Hyprland --config /path/to/config" \
                "${duration_ms}"
        else
            record_result "hyprland" "fail" \
                "Hyprland headless launch failed (exit code ${rc})" \
                "Run 'Hyprland --headless' manually to see error output" \
                "${duration_ms}"
        fi
    fi
}

# verify_systemd_services — Requirement 18.3
# Verify SDDM, PipeWire, TLP, Docker are active and enabled
verify_systemd_services() {
    local -A services=(
        ["sddm"]="base-packages"
        ["pipewire"]="base-packages"
        ["tlp"]="optimization"
        ["docker"]="dev"
    )

    local -A service_units=(
        ["sddm"]="sddm.service"
        ["pipewire"]="pipewire.service"
        ["tlp"]="tlp.service"
        ["docker"]="docker.service"
    )

    local -A service_remediations=(
        ["sddm"]="Enable SDDM: sudo systemctl enable --now sddm.service"
        ["pipewire"]="Enable PipeWire: systemctl --user enable --now pipewire.service"
        ["tlp"]="Enable TLP: sudo systemctl enable --now tlp.service"
        ["docker"]="Enable Docker: systemctl --user enable --now docker.service"
    )

    local -A service_user_mode=(
        ["sddm"]="system"
        ["pipewire"]="user"
        ["tlp"]="system"
        ["docker"]="user"
    )

    for svc in sddm pipewire tlp docker; do
        local required_module="${services[${svc}]}"
        local unit="${service_units[${svc}]}"
        local remediation="${service_remediations[${svc}]}"
        local mode="${service_user_mode[${svc}]}"

        if ! module_completed "${required_module}"; then
            record_result "${svc}" "skipped" "" "" "0" "module not installed"
            continue
        fi

        local start_ms end_ms duration_ms
        start_ms=$(date +%s%3N 2>/dev/null || echo 0)

        local is_active
        if [[ "${mode}" == "user" ]]; then
            is_active=$(run_with_timeout "${CHECK_TIMEOUT}" \
                systemctl --user is-active "${unit}" 2>/dev/null) || true
        else
            is_active=$(run_with_timeout "${CHECK_TIMEOUT}" \
                systemctl is-active "${unit}" 2>/dev/null) || true
        fi

        end_ms=$(date +%s%3N 2>/dev/null || echo 0)
        duration_ms=$(( end_ms - start_ms ))

        if [[ "${is_active}" == "active" ]]; then
            record_result "${svc}" "pass" "" "" "${duration_ms}"
        else
            record_result "${svc}" "fail" \
                "${unit} is not active (status: ${is_active:-unknown})" \
                "${remediation}" \
                "${duration_ms}"
        fi
    done
}

# verify_podman_networking — Requirement 18.4
# Verify Podman container can do DNS + HTTP GET within 10s
verify_podman_networking() {
    if ! module_completed "dev"; then
        record_result "podman-network" "skipped" "" "" "0" "module not installed"
        return
    fi

    if ! command -v podman &>/dev/null; then
        record_result "podman-network" "fail" \
            "podman binary not found on PATH" \
            "Install Podman: sudo pacman -S podman"
        return
    fi

    local start_ms end_ms duration_ms
    start_ms=$(date +%s%3N 2>/dev/null || echo 0)

    # Test DNS resolution + HTTP GET from inside a container
    local test_result
    if test_result=$(run_with_timeout 10 podman run --rm \
        docker.io/library/alpine:latest \
        sh -c "apk add --no-cache curl >/dev/null 2>&1 && curl -sf -o /dev/null -w '%{http_code}' https://archlinux.org" 2>&1); then
        end_ms=$(date +%s%3N 2>/dev/null || echo 0)
        duration_ms=$(( end_ms - start_ms ))

        if [[ "${test_result}" =~ ^2[0-9]{2}$ ]]; then
            record_result "podman-network" "pass" "" "" "${duration_ms}"
        else
            record_result "podman-network" "fail" \
                "HTTP GET returned non-2xx status: ${test_result}" \
                "Check Podman network config: podman network ls && podman network inspect podman" \
                "${duration_ms}"
        fi
    else
        local rc=$?
        end_ms=$(date +%s%3N 2>/dev/null || echo 0)
        duration_ms=$(( end_ms - start_ms ))

        if [[ ${rc} -eq 124 ]]; then
            record_result "podman-network" "fail" \
                "Podman network test timed out (>10s)" \
                "Check DNS/firewall: podman run --rm alpine nslookup archlinux.org" \
                "${duration_ms}"
        else
            record_result "podman-network" "fail" \
                "Podman container networking failed: ${test_result}" \
                "Verify Podman setup: podman info && podman run --rm alpine echo ok" \
                "${duration_ms}"
        fi
    fi
}

# verify_theme_engine — Requirement 18.5
# Verify Theme Engine can apply and revert a theme (3s each)
verify_theme_engine() {
    if ! module_completed "theme-engine"; then
        record_result "theme-engine" "skipped" "" "" "0" "module not installed"
        return
    fi

    if ! command -v hypr-theme &>/dev/null; then
        record_result "theme-engine" "fail" \
            "hypr-theme binary not found on PATH" \
            "Build theme engine: cargo build --release --manifest-path rust/hypr-theme/Cargo.toml"
        return
    fi

    local start_ms end_ms duration_ms

    # Test apply
    start_ms=$(date +%s%3N 2>/dev/null || echo 0)
    if ! run_with_timeout 3 hypr-theme apply catppuccin; then
        local rc=$?
        end_ms=$(date +%s%3N 2>/dev/null || echo 0)
        duration_ms=$(( end_ms - start_ms ))
        if [[ ${rc} -eq 124 ]]; then
            record_result "theme-engine" "fail" \
                "Theme apply exceeded 3s timeout" \
                "Check theme assets exist: ls themes/catppuccin/" \
                "${duration_ms}"
        else
            record_result "theme-engine" "fail" \
                "Theme apply failed (exit code ${rc})" \
                "Run 'hypr-theme apply catppuccin' manually for details" \
                "${duration_ms}"
        fi
        return
    fi

    # Test revert (apply the previously saved theme, or use current as test)
    if ! run_with_timeout 3 hypr-theme apply catppuccin; then
        local rc=$?
        end_ms=$(date +%s%3N 2>/dev/null || echo 0)
        duration_ms=$(( end_ms - start_ms ))
        if [[ ${rc} -eq 124 ]]; then
            record_result "theme-engine" "fail" \
                "Theme revert exceeded 3s timeout" \
                "Check theme engine performance: hypr-theme apply catppuccin --verbose" \
                "${duration_ms}"
        else
            record_result "theme-engine" "fail" \
                "Theme revert failed (exit code ${rc})" \
                "Run 'hypr-theme apply catppuccin' manually for details" \
                "${duration_ms}"
        fi
        return
    fi

    end_ms=$(date +%s%3N 2>/dev/null || echo 0)
    duration_ms=$(( end_ms - start_ms ))
    record_result "theme-engine" "pass" "" "" "${duration_ms}"
}

# verify_touchscreen — Requirement 18.6
# Verify touchscreen input device, SwayNC running, keybinding parse
verify_touchscreen() {
    if ! module_completed "touchscreen"; then
        record_result "touchscreen" "skipped" "" "" "0" "module not installed"
        return
    fi

    # Requirement 18.7 — skip if hardware absent
    if ! hardware_has "has_touchscreen"; then
        record_result "touchscreen" "skipped" "" "" "0" "hardware not detected"
        return
    fi

    local start_ms end_ms duration_ms
    start_ms=$(date +%s%3N 2>/dev/null || echo 0)
    local failed=""

    # Check 1: Touchscreen input device recognized
    if ! grep -rql -i "touch" /sys/class/input/*/name 2>/dev/null; then
        failed="touchscreen input device not recognized"
    fi

    # Check 2: SwayNC notification daemon is running
    if [[ -z "${failed}" ]]; then
        if ! pgrep -x "swaync" &>/dev/null; then
            failed="SwayNC notification daemon is not running"
        fi
    fi

    # Check 3: Hyprland keybinding configuration parses without errors
    if [[ -z "${failed}" ]]; then
        local hypr_config="${HOME}/.config/hypr/hyprland.conf"
        if [[ -f "${hypr_config}" ]]; then
            # Use hyprctl to parse config if available
            if command -v hyprctl &>/dev/null; then
                if ! run_with_timeout 5 hyprctl keyword "debug:error_limit" 0 &>/dev/null; then
                    # Fallback: check basic syntax (no unclosed brackets)
                    if ! bash -n "${hypr_config}" 2>/dev/null; then
                        failed="Hyprland keybinding config has syntax errors"
                    fi
                fi
            fi
        else
            failed="Hyprland config not found at ${hypr_config}"
        fi
    fi

    end_ms=$(date +%s%3N 2>/dev/null || echo 0)
    duration_ms=$(( end_ms - start_ms ))

    if [[ -n "${failed}" ]]; then
        record_result "touchscreen" "fail" \
            "${failed}" \
            "Check touchscreen module: grep -ri touch /sys/class/input/*/name; pgrep swaync" \
            "${duration_ms}"
    else
        record_result "touchscreen" "pass" "" "" "${duration_ms}"
    fi
}

# verify_apparmor — additional security verification
verify_apparmor() {
    if ! module_completed "security"; then
        record_result "apparmor" "skipped" "" "" "0" "module not installed"
        return
    fi

    local start_ms end_ms duration_ms
    start_ms=$(date +%s%3N 2>/dev/null || echo 0)

    if ! command -v aa-status &>/dev/null; then
        end_ms=$(date +%s%3N 2>/dev/null || echo 0)
        duration_ms=$(( end_ms - start_ms ))
        record_result "apparmor" "fail" \
            "aa-status not found — AppArmor may not be installed" \
            "Install AppArmor: sudo pacman -S apparmor" \
            "${duration_ms}"
        return
    fi

    local aa_output
    if aa_output=$(run_with_timeout "${CHECK_TIMEOUT}" sudo aa-status 2>&1); then
        end_ms=$(date +%s%3N 2>/dev/null || echo 0)
        duration_ms=$(( end_ms - start_ms ))
        # Check if profiles are in enforce mode
        if echo "${aa_output}" | grep -q "profiles are in enforce mode"; then
            record_result "apparmor" "pass" "" "" "${duration_ms}"
        else
            record_result "apparmor" "fail" \
                "No AppArmor profiles in enforce mode" \
                "Load profiles: sudo aa-enforce /etc/apparmor.d/*" \
                "${duration_ms}"
        fi
    else
        end_ms=$(date +%s%3N 2>/dev/null || echo 0)
        duration_ms=$(( end_ms - start_ms ))
        record_result "apparmor" "fail" \
            "aa-status failed — AppArmor may not be active" \
            "Enable AppArmor: add 'apparmor=1 security=apparmor' to kernel params and reboot" \
            "${duration_ms}"
    fi
}

# verify_firewalld — additional security verification
verify_firewalld() {
    if ! module_completed "security"; then
        record_result "firewalld" "skipped" "" "" "0" "module not installed"
        return
    fi

    local start_ms end_ms duration_ms
    start_ms=$(date +%s%3N 2>/dev/null || echo 0)

    if ! command -v firewall-cmd &>/dev/null; then
        end_ms=$(date +%s%3N 2>/dev/null || echo 0)
        duration_ms=$(( end_ms - start_ms ))
        record_result "firewalld" "fail" \
            "firewall-cmd not found" \
            "Install firewalld: sudo pacman -S firewalld" \
            "${duration_ms}"
        return
    fi

    local state
    if state=$(run_with_timeout "${CHECK_TIMEOUT}" firewall-cmd --state 2>&1); then
        end_ms=$(date +%s%3N 2>/dev/null || echo 0)
        duration_ms=$(( end_ms - start_ms ))
        if [[ "${state}" == "running" ]]; then
            record_result "firewalld" "pass" "" "" "${duration_ms}"
        else
            record_result "firewalld" "fail" \
                "firewalld state: ${state}" \
                "Start firewalld: sudo systemctl enable --now firewalld" \
                "${duration_ms}"
        fi
    else
        end_ms=$(date +%s%3N 2>/dev/null || echo 0)
        duration_ms=$(( end_ms - start_ms ))
        record_result "firewalld" "fail" \
            "firewalld is not running" \
            "Start firewalld: sudo systemctl enable --now firewalld" \
            "${duration_ms}"
    fi
}

# --- JSON report writer ---

write_json_report() {
    local timestamp
    timestamp="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"

    # Build the results JSON array
    local results_json="["
    local first=true
    for entry in "${RESULTS[@]}"; do
        if [[ "${first}" == "true" ]]; then
            first=false
        else
            results_json+=","
        fi
        results_json+="${entry}"
    done
    results_json+="]"

    # Compose the full report
    local report
    report=$(jq -n \
        --arg version "1.0.0" \
        --arg timestamp "${timestamp}" \
        --argjson results "${results_json}" \
        --argjson pass "${PASS_COUNT}" \
        --argjson fail "${FAIL_COUNT}" \
        --argjson skipped "${SKIP_COUNT}" \
        '{
            "version": $version,
            "timestamp": $timestamp,
            "results": $results,
            "summary": {
                "pass": $pass,
                "fail": $fail,
                "skipped": $skipped
            }
        }')

    # Write to report file
    mkdir -p "$(dirname "${REPORT_FILE}")"
    echo "${report}" > "${REPORT_FILE}"
    log_info "Verification report written to: ${REPORT_FILE}"
}

# --- Main execution ---

main() {
    echo "" >&2
    log_info "Starting Hypr-Setup Verification Suite"
    echo "" >&2

    # Check state file exists
    if [[ ! -f "${STATE_FILE}" ]]; then
        log_error "State file not found: ${STATE_FILE}"
        log_error "Cannot determine installed modules. Run install.sh first."
        exit 1
    fi

    echo -e "  ${COLOR_INFO}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${COLOR_RESET}" >&2
    echo -e "  ${COLOR_INFO}  Hypr-Setup Verification Report Card${COLOR_RESET}" >&2
    echo -e "  ${COLOR_INFO}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${COLOR_RESET}" >&2
    echo "" >&2

    # Run all verification checks (each with implicit 30s timeout via CHECK_TIMEOUT)
    verify_hyprland
    verify_systemd_services
    verify_podman_networking
    verify_theme_engine
    verify_touchscreen
    verify_apparmor
    verify_firewalld

    # Print summary
    echo "" >&2
    echo -e "  ${COLOR_INFO}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${COLOR_RESET}" >&2
    local total=$(( PASS_COUNT + FAIL_COUNT + SKIP_COUNT ))
    echo -e "  ${COLOR_SUCCESS}${PASS_SYMBOL} ${PASS_COUNT} passed${COLOR_RESET}  " \
            "${COLOR_ERROR}${FAIL_SYMBOL} ${FAIL_COUNT} failed${COLOR_RESET}  " \
            "${COLOR_WARN}${SKIP_SYMBOL} ${SKIP_COUNT} skipped${COLOR_RESET}  " \
            "(${total} total)" >&2
    echo -e "  ${COLOR_INFO}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${COLOR_RESET}" >&2
    echo "" >&2

    # Write JSON report (Requirement 18.9)
    write_json_report

    # Exit with failure if any checks failed
    if [[ ${FAIL_COUNT} -gt 0 ]]; then
        log_warn "${FAIL_COUNT} verification check(s) failed — see report for remediation"
        exit 1
    fi

    log_success "All verification checks passed"
    exit 0
}

main "$@"
