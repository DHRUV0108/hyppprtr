#!/bin/bash
# Hypr-Setup — Module 20: Post-Install Verification
# Sources and executes scripts/verify.sh to validate all installed components.
# Follows continue-on-failure: if verification fails, log the error but exit 0.
#
# Requirements: 18.1

# Resolve project root relative to this script
MODULE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${MODULE_DIR}/.." && pwd)"

# Source shared libraries
# shellcheck source=lib/common.sh
source "${PROJECT_ROOT}/lib/common.sh"

# --- Configuration ---
VERIFY_SCRIPT="${PROJECT_ROOT}/scripts/verify.sh"

# --- Execute verification suite ---
log_info "Starting post-install verification suite"

if [[ ! -f "${VERIFY_SCRIPT}" ]]; then
    log_error "Verification script not found: ${VERIFY_SCRIPT}"
    log_warn "Skipping verification — script missing"
    exit 0
fi

if [[ ! -x "${VERIFY_SCRIPT}" ]]; then
    chmod +x "${VERIFY_SCRIPT}"
fi

# Source and execute verify.sh in current shell context
# This allows verify.sh to use log_info, log_error, etc. from common.sh
source "${VERIFY_SCRIPT}"
verify_exit=$?

if [[ ${verify_exit} -eq 0 ]]; then
    log_success "Module 20 (verify) complete: verification suite passed"
else
    log_error "Verification suite failed with exit code ${verify_exit}"
    log_warn "Continuing despite verification failures — review report for details"
fi

exit 0
