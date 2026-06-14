#!/bin/bash
#
# Hypr-Setup — Module 11: Dashboard (Ratatui TUI + Obsidian Second Brain)
#
# Provisions the integrated system monitor and knowledge base:
#   1. Build and install hypr-dash (Ratatui TUI system monitor)
#   2. Build and install hypr-semantic (Obsidian semantic linking daemon)
#   3. Install Obsidian note-taking application
#   4. Configure Obsidian vault at ~/second-brain/ with PARA structure
#   5. Install Obsidian community plugins: Homepage, Dataview, Templater, Projects, Kanban
#   6. Register hypr-semantic as a systemd user service
#
# Uses install_or_skip for continue-on-failure pattern.
# Exit 0 even if individual steps fail.
#
# Requirements: 11.1, 11.4, 11.5, 11.6, 11.7
#

# Resolve project root relative to this module
MODULE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${MODULE_DIR}/.." && pwd)"

# --- Configuration ---
INSTALL_BIN_DIR="${HOME}/.local/bin"
HYPR_DASH_CRATE="${PROJECT_ROOT}/rust/hypr-dash"
HYPR_SEMANTIC_CRATE="${PROJECT_ROOT}/rust/hypr-semantic"
VAULT_DIR="${HOME}/second-brain"
OBSIDIAN_PLUGINS_DIR="${VAULT_DIR}/.obsidian/plugins"
SYSTEMD_USER_DIR="${HOME}/.config/systemd/user"

# ============================================================================
# 1. Build and install hypr-dash (Ratatui TUI)
# ============================================================================
log_info "Dashboard: Building hypr-dash (Ratatui TUI system monitor)..."

if [[ ! -f "${HYPR_DASH_CRATE}/Cargo.toml" ]]; then
    log_warn "Dashboard: Cargo.toml not found at ${HYPR_DASH_CRATE} — skipping hypr-dash build"
else
    if command -v cargo &>/dev/null; then
        log_info "Dashboard: Running cargo build --release for hypr-dash..."
        if cargo build --release --manifest-path "${HYPR_DASH_CRATE}/Cargo.toml" 2>&1 | while IFS= read -r line; do
            log_info "Dashboard: [cargo] ${line}"
        done; then
            log_success "Dashboard: hypr-dash built successfully"
        else
            log_warn "Dashboard: hypr-dash build failed — continuing"
        fi
    else
        log_warn "Dashboard: cargo not found — skipping hypr-dash build"
    fi
fi

# Install hypr-dash binary
log_info "Dashboard: Installing hypr-dash binary..."
mkdir -p "${INSTALL_BIN_DIR}"

HYPR_DASH_BINARY="${HYPR_DASH_CRATE}/target/release/hypr-dash"
if [[ -f "${HYPR_DASH_BINARY}" ]]; then
    if cp "${HYPR_DASH_BINARY}" "${INSTALL_BIN_DIR}/hypr-dash"; then
        chmod +x "${INSTALL_BIN_DIR}/hypr-dash"
        log_success "Dashboard: Installed hypr-dash to ${INSTALL_BIN_DIR}/hypr-dash"
    else
        log_warn "Dashboard: Failed to copy hypr-dash binary to ${INSTALL_BIN_DIR}/ — continuing"
    fi
else
    log_warn "Dashboard: hypr-dash binary not found at ${HYPR_DASH_BINARY} — skipping install"
fi

# ============================================================================
# 2. Build and install hypr-semantic (Obsidian semantic linking daemon)
# ============================================================================
log_info "Dashboard: Building hypr-semantic (semantic linking daemon)..."

if [[ ! -f "${HYPR_SEMANTIC_CRATE}/Cargo.toml" ]]; then
    log_warn "Dashboard: Cargo.toml not found at ${HYPR_SEMANTIC_CRATE} — skipping hypr-semantic build"
else
    if command -v cargo &>/dev/null; then
        log_info "Dashboard: Running cargo build --release for hypr-semantic..."
        if cargo build --release --manifest-path "${HYPR_SEMANTIC_CRATE}/Cargo.toml" 2>&1 | while IFS= read -r line; do
            log_info "Dashboard: [cargo] ${line}"
        done; then
            log_success "Dashboard: hypr-semantic built successfully"
        else
            log_warn "Dashboard: hypr-semantic build failed — continuing"
        fi
    else
        log_warn "Dashboard: cargo not found — skipping hypr-semantic build"
    fi
fi

# Install hypr-semantic binary
log_info "Dashboard: Installing hypr-semantic binary..."

HYPR_SEMANTIC_BINARY="${HYPR_SEMANTIC_CRATE}/target/release/hypr-semantic"
if [[ -f "${HYPR_SEMANTIC_BINARY}" ]]; then
    if cp "${HYPR_SEMANTIC_BINARY}" "${INSTALL_BIN_DIR}/hypr-semantic"; then
        chmod +x "${INSTALL_BIN_DIR}/hypr-semantic"
        log_success "Dashboard: Installed hypr-semantic to ${INSTALL_BIN_DIR}/hypr-semantic"
    else
        log_warn "Dashboard: Failed to copy hypr-semantic binary to ${INSTALL_BIN_DIR}/ — continuing"
    fi
else
    log_warn "Dashboard: hypr-semantic binary not found at ${HYPR_SEMANTIC_BINARY} — skipping install"
fi

# ============================================================================
# 3. Install Obsidian
# ============================================================================
log_info "Dashboard: Installing Obsidian..."

install_or_skip "obsidian"

# ============================================================================
# 4. Configure Obsidian vault at ~/second-brain/ with PARA structure
# ============================================================================
log_info "Dashboard: Configuring Obsidian vault with PARA structure..."

PARA_FOLDERS=("Projects" "Areas" "Resources" "Archive")

if [[ -d "${VAULT_DIR}" ]]; then
    log_info "Dashboard: Vault directory already exists at ${VAULT_DIR} — ensuring PARA folders"
else
    mkdir -p "${VAULT_DIR}"
    log_success "Dashboard: Created vault directory at ${VAULT_DIR}"
fi

for folder in "${PARA_FOLDERS[@]}"; do
    if [[ -d "${VAULT_DIR}/${folder}" ]]; then
        log_info "Dashboard: PARA folder already exists — ${folder}"
    else
        mkdir -p "${VAULT_DIR}/${folder}"
        log_success "Dashboard: Created PARA folder — ${folder}"
    fi
done

# Create .obsidian directory for vault settings
mkdir -p "${VAULT_DIR}/.obsidian"

# Create a minimal workspace config if not present
if [[ ! -f "${VAULT_DIR}/.obsidian/app.json" ]]; then
    cat > "${VAULT_DIR}/.obsidian/app.json" << 'EOF'
{
  "alwaysUpdateLinks": true,
  "newFileLocation": "folder",
  "newFileFolderPath": "Projects",
  "attachmentFolderPath": "Resources/attachments"
}
EOF
    log_success "Dashboard: Created Obsidian app.json configuration"
fi

log_success "Dashboard: Obsidian vault PARA structure configured"

# ============================================================================
# 5. Install Obsidian community plugins
# ============================================================================
log_info "Dashboard: Installing Obsidian community plugins..."

mkdir -p "${OBSIDIAN_PLUGINS_DIR}"

# Plugin definitions: directory-name → GitHub repo
declare -A PLUGINS=(
    ["homepage"]="mirnovov/obsidian-homepage"
    ["dataview"]="blacksmithgu/obsidian-dataview"
    ["templater-obsidian"]="SilentVoid13/Templater"
    ["obsidian-projects"]="marcusolsson/obsidian-projects"
    ["obsidian-kanban"]="mgmeyers/obsidian-kanban"
)

install_obsidian_plugin() {
    local plugin_id="$1"
    local repo="$2"
    local plugin_dir="${OBSIDIAN_PLUGINS_DIR}/${plugin_id}"

    if [[ -d "${plugin_dir}" ]]; then
        log_info "Dashboard: Plugin already installed — ${plugin_id}"
        return 0
    fi

    log_info "Dashboard: Installing plugin — ${plugin_id} from ${repo}..."
    mkdir -p "${plugin_dir}"

    # Download latest release manifest and main.js from GitHub
    local release_url="https://github.com/${repo}/releases/latest/download"

    local dl_success=true

    # Download main.js (required)
    if command -v curl &>/dev/null; then
        if ! curl -sSL "${release_url}/main.js" -o "${plugin_dir}/main.js" 2>/dev/null; then
            dl_success=false
        fi
        # Download manifest.json (required)
        if ! curl -sSL "${release_url}/manifest.json" -o "${plugin_dir}/manifest.json" 2>/dev/null; then
            dl_success=false
        fi
        # Download styles.css (optional, some plugins have it)
        curl -sSL "${release_url}/styles.css" -o "${plugin_dir}/styles.css" 2>/dev/null || true
    elif command -v wget &>/dev/null; then
        if ! wget -q "${release_url}/main.js" -O "${plugin_dir}/main.js" 2>/dev/null; then
            dl_success=false
        fi
        if ! wget -q "${release_url}/manifest.json" -O "${plugin_dir}/manifest.json" 2>/dev/null; then
            dl_success=false
        fi
        wget -q "${release_url}/styles.css" -O "${plugin_dir}/styles.css" 2>/dev/null || true
    else
        log_warn "Dashboard: Neither curl nor wget available — cannot download plugin ${plugin_id}"
        dl_success=false
    fi

    if [[ "${dl_success}" == "true" ]] && [[ -f "${plugin_dir}/main.js" ]] && [[ -f "${plugin_dir}/manifest.json" ]]; then
        log_success "Dashboard: Installed plugin — ${plugin_id}"
    else
        log_warn "Dashboard: Failed to download plugin ${plugin_id} — continuing"
        # Clean up partial download
        rm -rf "${plugin_dir}"
    fi

    return 0
}

for plugin_id in "${!PLUGINS[@]}"; do
    install_obsidian_plugin "${plugin_id}" "${PLUGINS[${plugin_id}]}"
done

# Enable installed plugins in community-plugins.json
COMMUNITY_PLUGINS_FILE="${VAULT_DIR}/.obsidian/community-plugins.json"
if [[ ! -f "${COMMUNITY_PLUGINS_FILE}" ]]; then
    # Write array of enabled plugin IDs
    printf '[\n' > "${COMMUNITY_PLUGINS_FILE}"
    first=true
    for plugin_id in "${!PLUGINS[@]}"; do
        if [[ -d "${OBSIDIAN_PLUGINS_DIR}/${plugin_id}" ]]; then
            if [[ "${first}" == "true" ]]; then
                printf '  "%s"' "${plugin_id}" >> "${COMMUNITY_PLUGINS_FILE}"
                first=false
            else
                printf ',\n  "%s"' "${plugin_id}" >> "${COMMUNITY_PLUGINS_FILE}"
            fi
        fi
    done
    printf '\n]\n' >> "${COMMUNITY_PLUGINS_FILE}"
    log_success "Dashboard: Created community-plugins.json with enabled plugins"
else
    log_info "Dashboard: community-plugins.json already exists — skipping"
fi

log_success "Dashboard: Obsidian plugins installation complete"

# ============================================================================
# 6. Register hypr-semantic as systemd user service
# ============================================================================
log_info "Dashboard: Registering hypr-semantic as systemd user service..."

mkdir -p "${SYSTEMD_USER_DIR}"

SERVICE_FILE="${SYSTEMD_USER_DIR}/hypr-semantic.service"

if [[ -f "${SERVICE_FILE}" ]]; then
    log_info "Dashboard: hypr-semantic.service already exists — skipping creation"
else
    cat > "${SERVICE_FILE}" << EOF
[Unit]
Description=Hypr-Semantic — Obsidian vault semantic linking daemon
Documentation=https://github.com/hypr-setup/hypr-semantic
After=network.target

[Service]
Type=simple
ExecStart=${INSTALL_BIN_DIR}/hypr-semantic
Restart=on-failure
RestartSec=10
Environment=VAULT_PATH=${VAULT_DIR}
Environment=RUST_LOG=info

[Install]
WantedBy=default.target
EOF
    log_success "Dashboard: Created ${SERVICE_FILE}"
fi

# Reload systemd user daemon and enable the service
if command -v systemctl &>/dev/null; then
    if systemctl --user daemon-reload 2>/dev/null; then
        log_success "Dashboard: systemd user daemon reloaded"
    else
        log_warn "Dashboard: Failed to reload systemd user daemon — continuing"
    fi

    if systemctl --user enable --now hypr-semantic.service 2>/dev/null; then
        log_success "Dashboard: hypr-semantic.service enabled and started"
    else
        log_warn "Dashboard: Failed to enable hypr-semantic.service — it may start on next login"
    fi
else
    log_warn "Dashboard: systemctl not found — skipping service activation"
fi

# ============================================================================
# Done — exit 0 regardless of individual failures
# ============================================================================
log_success "Dashboard: Module complete"
exit 0
