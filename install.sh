#!/bin/bash
#
# Hypr-Setup — Modular Hyprland Desktop Environment Installer
# Target: Arch Linux (HP EliteBook 840 G1)
#
# Usage: ./install.sh [--skip <module1,module2,...>] [--only <module1,module2,...>]
#
# This is the master entry point that orchestrates all installation modules.
#

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- Source shared libraries ---
source "${SCRIPT_DIR}/lib/colors.sh"
source "${SCRIPT_DIR}/lib/common.sh"
source "${SCRIPT_DIR}/lib/hardware.sh"

# --- CLI Argument Parsing ---
SKIP_MODULES=()
ONLY_MODULES=()

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --skip)
                if [[ -z "${2:-}" ]]; then
                    log_error "--skip requires a comma-separated list of module names"
                    exit 1
                fi
                IFS=',' read -ra SKIP_MODULES <<< "$2"
                shift 2
                ;;
            --only)
                if [[ -z "${2:-}" ]]; then
                    log_error "--only requires a comma-separated list of module names"
                    exit 1
                fi
                IFS=',' read -ra ONLY_MODULES <<< "$2"
                shift 2
                ;;
            -h|--help)
                echo "Usage: ./install.sh [--skip <mod1,mod2,...>] [--only <mod1,mod2,...>]"
                echo ""
                echo "Options:"
                echo "  --skip <modules>  Exclude listed modules from execution"
                echo "  --only <modules>  Execute ONLY listed modules"
                echo "  -h, --help        Show this help message"
                echo ""
                echo "Module names are derived from files in modules/ by stripping"
                echo "the numeric prefix and .sh suffix (e.g., 01-preflight.sh → preflight)"
                exit 0
                ;;
            *)
                log_error "Unknown argument: $1"
                echo "Usage: ./install.sh [--skip <mod1,mod2,...>] [--only <mod1,mod2,...>]"
                exit 1
                ;;
        esac
    done
}

# --- Validate mutual exclusivity of --skip and --only ---
validate_flags() {
    if [[ ${#SKIP_MODULES[@]} -gt 0 && ${#ONLY_MODULES[@]} -gt 0 ]]; then
        log_error "Flags --skip and --only are mutually exclusive. Use one or the other."
        exit 1
    fi
}

# --- Module Discovery ---
# Discovers all modules in modules/ directory, sorted by numeric prefix.
# Returns an associative array mapping module names to file paths.
declare -a ALL_MODULE_NAMES=()
declare -A MODULE_FILES=()

discover_modules() {
    local modules_dir="${SCRIPT_DIR}/modules"
    local files=()

    # Find all .sh files in modules/ (exclude .gitkeep and non-script files)
    while IFS= read -r -d '' file; do
        files+=("$file")
    done < <(find "${modules_dir}" -maxdepth 1 -name '*.sh' -print0 2>/dev/null | sort -z)

    # Sort files by basename (numeric prefix ensures correct order)
    IFS=$'\n' files=($(printf '%s\n' "${files[@]}" | sort)); unset IFS

    for file in "${files[@]}"; do
        local basename
        basename="$(basename "$file")"
        # Strip numeric prefix (digits and dash) and .sh suffix
        # e.g., "01-preflight.sh" → "preflight"
        local name
        name="$(echo "$basename" | sed 's/^[0-9]*-//' | sed 's/\.sh$//')"
        ALL_MODULE_NAMES+=("$name")
        MODULE_FILES["$name"]="$file"
    done
}

# --- Validate module names against discovered modules ---
validate_module_names() {
    local -a names_to_check=("$@")
    local -a invalid_names=()

    for name in "${names_to_check[@]}"; do
        if [[ -z "${MODULE_FILES[$name]+_}" ]]; then
            invalid_names+=("$name")
        fi
    done

    if [[ ${#invalid_names[@]} -gt 0 ]]; then
        log_error "Invalid module name(s): ${invalid_names[*]}"
        log_error "Valid modules: ${ALL_MODULE_NAMES[*]}"
        exit 1
    fi
}

# --- Build execution plan ---
# Returns the list of modules to execute based on --skip/--only flags
declare -a EXECUTION_PLAN=()

build_execution_plan() {
    if [[ ${#ONLY_MODULES[@]} -gt 0 ]]; then
        # --only: execute only the listed modules (in discovery order)
        for name in "${ALL_MODULE_NAMES[@]}"; do
            for only in "${ONLY_MODULES[@]}"; do
                if [[ "$name" == "$only" ]]; then
                    EXECUTION_PLAN+=("$name")
                    break
                fi
            done
        done
    elif [[ ${#SKIP_MODULES[@]} -gt 0 ]]; then
        # --skip: exclude listed modules
        for name in "${ALL_MODULE_NAMES[@]}"; do
            local skip=false
            for s in "${SKIP_MODULES[@]}"; do
                if [[ "$name" == "$s" ]]; then
                    skip=true
                    break
                fi
            done
            if [[ "$skip" == false ]]; then
                EXECUTION_PLAN+=("$name")
            fi
        done
    else
        # No filter: run all modules
        EXECUTION_PLAN=("${ALL_MODULE_NAMES[@]}")
    fi
}

# --- Display banner ---
display_banner() {
    if [[ -f "${SCRIPT_DIR}/assets/banner.txt" ]]; then
        cat "${SCRIPT_DIR}/assets/banner.txt"
    fi
    echo ""
}

# --- Display execution plan ---
display_plan() {
    echo -e "${COLOR_INFO}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${COLOR_RESET}"
    echo -e "${COLOR_INFO}  Execution Plan (${#EXECUTION_PLAN[@]} modules)${COLOR_RESET}"
    echo -e "${COLOR_INFO}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${COLOR_RESET}"
    local i=1
    for name in "${EXECUTION_PLAN[@]}"; do
        echo -e "  ${COLOR_SUCCESS}${i}.${COLOR_RESET} ${name}"
        ((i++))
    done
    echo -e "${COLOR_INFO}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${COLOR_RESET}"
    echo ""
}

# --- Disk space warning ---
check_disk_space() {
    local disk_free_gb
    disk_free_gb="$(detect_disk_free)"

    if [[ "$disk_free_gb" -lt 2 ]]; then
        log_warn "Available disk space is less than 2 GB (${disk_free_gb} GB)."
        echo -e "${COLOR_WARN}WARNING: Insufficient disk space (${disk_free_gb} GB free).${COLOR_RESET}"
        echo -n "Do you want to continue anyway? [y/N] "
        read -r response
        if [[ ! "$response" =~ ^[Yy]$ ]]; then
            log_error "Installation aborted due to insufficient disk space."
            exit 1
        fi
    fi
}

# --- Sequential execution loop with continue-on-failure and idempotent resume ---
declare -a SUCCEEDED_MODULES=()
declare -a FAILED_MODULES=()
declare -a SKIPPED_MODULES=()

execute_modules() {
    for name in "${EXECUTION_PLAN[@]}"; do
        local module_file="${MODULE_FILES[$name]}"

        # Idempotent resume: check if module is already completed in state.json
        local status
        status="$(state_get "modules.${name}.status")"
        if [[ "$status" == "completed" ]]; then
            log_info "Module '${name}' already completed — skipping (idempotent resume)"
            SKIPPED_MODULES+=("$name")
            continue
        fi

        log_info "Module: ${name} — starting"

        # Execute module in a subshell to isolate failures
        local exit_code=0
        (
            source "$module_file"
        ) || exit_code=$?

        if [[ $exit_code -eq 0 ]]; then
            log_success "Module: ${name} — completed"
            state_set "modules.${name}.status" "completed"
            state_set "modules.${name}.timestamp" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
            SUCCEEDED_MODULES+=("$name")
        else
            log_error "Module: ${name} — failed (exit code ${exit_code})"
            state_set "modules.${name}.status" "failed"
            state_set "modules.${name}.error" "exit code ${exit_code}"
            state_set "modules.${name}.exit_code" "${exit_code}"
            state_set "modules.${name}.timestamp" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
            FAILED_MODULES+=("$name")
        fi
    done

    # Count modules that were in --skip list (not in execution plan at all)
    if [[ ${#SKIP_MODULES[@]} -gt 0 ]]; then
        for name in "${SKIP_MODULES[@]}"; do
            SKIPPED_MODULES+=("$name")
        done
    fi
}

# --- Summary report ---
display_summary() {
    local total=${#EXECUTION_PLAN[@]}
    local succeeded=${#SUCCEEDED_MODULES[@]}
    local failed=${#FAILED_MODULES[@]}
    local skipped=${#SKIPPED_MODULES[@]}

    echo ""
    echo -e "${COLOR_INFO}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${COLOR_RESET}"
    echo -e "${COLOR_INFO}  Installation Summary${COLOR_RESET}"
    echo -e "${COLOR_INFO}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${COLOR_RESET}"
    echo ""

    echo -e "  ${COLOR_SUCCESS}Succeeded:${COLOR_RESET} ${succeeded}"
    if [[ ${succeeded} -gt 0 ]]; then
        for name in "${SUCCEEDED_MODULES[@]}"; do
            echo -e "    ${COLOR_SUCCESS}✓${COLOR_RESET} ${name}"
        done
    fi

    echo ""
    echo -e "  ${COLOR_ERROR}Failed:${COLOR_RESET} ${failed}"
    if [[ ${failed} -gt 0 ]]; then
        for name in "${FAILED_MODULES[@]}"; do
            echo -e "    ${COLOR_ERROR}✗${COLOR_RESET} ${name}"
        done
    fi

    echo ""
    echo -e "  ${COLOR_WARN}Skipped:${COLOR_RESET} ${skipped}"
    if [[ ${skipped} -gt 0 ]]; then
        for name in "${SKIPPED_MODULES[@]}"; do
            echo -e "    ${COLOR_WARN}⊘${COLOR_RESET} ${name}"
        done
    fi

    echo ""
    echo -e "${COLOR_INFO}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${COLOR_RESET}"
    echo -e "  Total: ${succeeded} succeeded, ${failed} failed, ${skipped} skipped"
    echo -e "${COLOR_INFO}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${COLOR_RESET}"
    echo ""

    log_info "Installation summary: ${succeeded} succeeded, ${failed} failed, ${skipped} skipped"
}

# === MAIN ===

main() {
    # 1. Parse CLI arguments
    parse_args "$@"

    # 2. Validate mutual exclusivity
    validate_flags

    # 3. Discover modules from modules/ directory
    discover_modules

    # 4. Validate module names in --skip or --only
    if [[ ${#SKIP_MODULES[@]} -gt 0 ]]; then
        validate_module_names "${SKIP_MODULES[@]}"
    fi
    if [[ ${#ONLY_MODULES[@]} -gt 0 ]]; then
        validate_module_names "${ONLY_MODULES[@]}"
    fi

    # 5. Build execution plan
    build_execution_plan

    # 6. Display banner
    display_banner

    # 7. Run hardware detection
    detect_hardware

    # 8. Check disk space (warn if < 2GB)
    check_disk_space

    # 9. Display execution plan
    display_plan

    # 10. Record start time in state
    state_set "started_at" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
    state_set "version" "1.0.0"

    # 11. Execute modules
    execute_modules

    # 12. Record completion time
    state_set "completed_at" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"

    # 13. Display summary report
    display_summary

    # Exit with non-zero if any module failed
    if [[ ${#FAILED_MODULES[@]} -gt 0 ]]; then
        exit 1
    fi
}

main "$@"
