#!/bin/bash
# deploy-containerized-manifest.sh
# Deploys the containerized tools manifest to the hypr-setup state directory.
# This script is called during installation to document all containerized tools,
# their runtimes, images, network config, and bind mounts.
#
# Requirement 19.4: Document all containerized tools and their access patterns
# in a manifest file at ~/.local/share/hypr-setup/containerized-tools.json

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR="${HOME}/.local/share/hypr-setup"
MANIFEST_SOURCE="${SCRIPT_DIR}/containerized-tools.json"
MANIFEST_DEST="${STATE_DIR}/containerized-tools.json"

# Source common library if available (for logging)
if [[ -f "${SCRIPT_DIR}/../lib/common.sh" ]]; then
    source "${SCRIPT_DIR}/../lib/common.sh"
else
    # Minimal fallback logging
    log_info() { echo "[INFO]  $*"; }
    log_success() { echo "[OK]    $*"; }
    log_error() { echo "[ERROR] $*" >&2; }
fi

# Ensure state directory exists
if [[ ! -d "${STATE_DIR}" ]]; then
    mkdir -p "${STATE_DIR}"
    log_info "Created state directory: ${STATE_DIR}"
fi

# Validate source manifest exists
if [[ ! -f "${MANIFEST_SOURCE}" ]]; then
    log_error "Manifest source not found: ${MANIFEST_SOURCE}"
    exit 1
fi

# Validate JSON is well-formed (if jq available)
if command -v jq &>/dev/null; then
    if ! jq empty "${MANIFEST_SOURCE}" 2>/dev/null; then
        log_error "Invalid JSON in manifest: ${MANIFEST_SOURCE}"
        exit 1
    fi
fi

# Deploy manifest
cp "${MANIFEST_SOURCE}" "${MANIFEST_DEST}"
chmod 644 "${MANIFEST_DEST}"

log_success "Deployed containerized tools manifest to ${MANIFEST_DEST}"
