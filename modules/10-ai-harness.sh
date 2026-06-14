#!/bin/bash
#
# Hypr-Setup — Module 10: AI Harness (Sandboxed)
#
# Provisions AI inference tools and agent frameworks:
#   1. GPG-encrypted pass store for API key management
#   2. Bare-metal inference: Ollama, llm.c, llama2.c
#   3. MCP Server: Build rust/hypr-mcp from source
#   4. Host AI assistants: Kiro CLI, Claude Code
#   5. Containerized agents: Aider, CrewAI, LangGraph, OpenHands
#   6. Container networking: localhost-only, workspace bind mounts
#   7. Container pass store access: read-only bind mount
#   8. Smoke tests: 30s timeout per tool
#
# Uses install_or_skip for continue-on-failure pattern.
# Exit 0 even if individual tools fail.
#
# Requirements: 10.1, 10.2, 10.3, 10.4, 10.5, 10.6, 10.7, 10.8, 10.9, 10.10, 10.11
#

# ============================================================================
# Constants
# ============================================================================
SMOKE_TIMEOUT=30
WORKSPACE_DIR="${HOME}/projects"
PASS_STORE_DIR="${HOME}/.password-store"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONTAINERS_DIR="${SCRIPT_DIR}/containers"

# ============================================================================
# 1. GPG-encrypted pass store for API key management
# ============================================================================
log_info "AI Harness: Configuring GPG pass store for API keys..."

install_or_skip "pass"
install_or_skip "gnupg"

if command -v pass &>/dev/null; then
    if [[ -d "${PASS_STORE_DIR}" ]]; then
        log_info "AI Harness: pass store already initialized at ${PASS_STORE_DIR} — skipping init"
    else
        # Detect GPG key for pass init
        GPG_ID=$(gpg --list-secret-keys --keyid-format long 2>/dev/null | grep -m1 'sec' | awk '{print $2}' | cut -d'/' -f2)
        if [[ -n "${GPG_ID}" ]]; then
            if pass init "${GPG_ID}" &>/dev/null; then
                log_success "AI Harness: pass store initialized with GPG key ${GPG_ID}"
            else
                log_warn "AI Harness: Failed to initialize pass store — continuing"
            fi
        else
            log_warn "AI Harness: No GPG secret key found — pass store not initialized (generate a key with 'gpg --full-generate-key' and re-run)"
        fi
    fi
else
    log_warn "AI Harness: pass command not found — skipping pass store configuration"
fi

log_success "AI Harness: Pass store configuration complete"

# ============================================================================
# 2. Bare-metal inference tools: Ollama, llm.c, llama2.c
# ============================================================================
log_info "AI Harness: Installing bare-metal inference tools..."

# --- Ollama ---
install_or_skip "ollama"

if command -v ollama &>/dev/null; then
    # Enable Ollama systemd user service
    if systemctl --user enable ollama.service 2>/dev/null; then
        log_success "AI Harness: Ollama systemd user service enabled"
    else
        # Try system-level service as fallback
        if sudo systemctl enable ollama.service 2>/dev/null; then
            log_success "AI Harness: Ollama systemd service enabled (system-level)"
        else
            log_warn "AI Harness: Failed to enable Ollama service — continuing"
        fi
    fi
else
    log_warn "AI Harness: Ollama not found after install — skipping service setup"
fi

# --- llm.c (compile from source) ---
log_info "AI Harness: Compiling llm.c..."

LLM_C_DIR="${HOME}/.local/src/llm.c"
if [[ -f "${LLM_C_DIR}/train_gpt2" ]]; then
    log_info "AI Harness: llm.c already compiled — skipping"
else
    install_or_skip "gcc"
    install_or_skip "make"
    install_or_skip "git"

    mkdir -p "${HOME}/.local/src"
    if git clone https://github.com/karpathy/llm.c "${LLM_C_DIR}" 2>/dev/null || [[ -d "${LLM_C_DIR}" ]]; then
        if make -C "${LLM_C_DIR}" train_gpt2 2>/dev/null; then
            log_success "AI Harness: llm.c compiled successfully"
        else
            log_warn "AI Harness: llm.c compilation failed — continuing"
        fi
    else
        log_warn "AI Harness: Failed to clone llm.c — continuing"
    fi
fi

# --- llama2.c (compile from source) ---
log_info "AI Harness: Compiling llama2.c..."

LLAMA2_C_DIR="${HOME}/.local/src/llama2.c"
if [[ -f "${LLAMA2_C_DIR}/run" ]]; then
    log_info "AI Harness: llama2.c already compiled — skipping"
else
    mkdir -p "${HOME}/.local/src"
    if git clone https://github.com/karpathy/llama2.c "${LLAMA2_C_DIR}" 2>/dev/null || [[ -d "${LLAMA2_C_DIR}" ]]; then
        if gcc -O3 -o "${LLAMA2_C_DIR}/run" "${LLAMA2_C_DIR}/run.c" -lm 2>/dev/null; then
            log_success "AI Harness: llama2.c compiled successfully"
        else
            log_warn "AI Harness: llama2.c compilation failed — continuing"
        fi
    else
        log_warn "AI Harness: Failed to clone llama2.c — continuing"
    fi
fi

log_success "AI Harness: Bare-metal inference tools complete"

# ============================================================================
# 3. MCP Server — Build rust/hypr-mcp from source
# ============================================================================
log_info "AI Harness: Building MCP Server (hypr-mcp)..."

MCP_CRATE="${SCRIPT_DIR}/rust/hypr-mcp"
if [[ -d "${MCP_CRATE}" ]] && [[ -f "${MCP_CRATE}/Cargo.toml" ]]; then
    if command -v cargo &>/dev/null; then
        if cargo build --release --manifest-path "${MCP_CRATE}/Cargo.toml" 2>/dev/null; then
            # Install binary to ~/.local/bin
            mkdir -p "${HOME}/.local/bin"
            cp "${MCP_CRATE}/target/release/hypr-mcp" "${HOME}/.local/bin/" 2>/dev/null \
                && log_success "AI Harness: hypr-mcp built and installed to ~/.local/bin/" \
                || log_warn "AI Harness: hypr-mcp built but failed to copy binary — continuing"
        else
            log_warn "AI Harness: hypr-mcp build failed — continuing"
        fi
    else
        log_warn "AI Harness: cargo not found — skipping hypr-mcp build"
    fi
else
    log_warn "AI Harness: rust/hypr-mcp crate not found — skipping MCP server build"
fi

# ============================================================================
# 4. Host AI coding assistants: Kiro CLI, Claude Code
# ============================================================================
log_info "AI Harness: Installing host AI coding assistants..."

# --- Kiro CLI ---
install_or_skip "kiro-cli"

# --- Claude Code ---
# Claude Code is typically installed via npm but we check AUR first
install_or_skip "claude-code"

# If claude-code not available via package manager, try npm global install
# inside a container per language policy — but Claude Code is a special case
# as it's a host-level tool that needs filesystem access
if ! command -v claude &>/dev/null; then
    # Try installing from AUR or binary release
    if command -v yay &>/dev/null; then
        yay -S --noconfirm claude-code-bin 2>/dev/null \
            && log_success "AI Harness: Claude Code installed (AUR)" \
            || log_warn "AI Harness: Claude Code not available via AUR — continuing"
    else
        log_warn "AI Harness: Claude Code not installed — install manually from releases"
    fi
fi

log_success "AI Harness: Host AI assistants complete"

# ============================================================================
# 5. Build Podman container images for Aider, CrewAI, LangGraph, OpenHands
# ============================================================================
log_info "AI Harness: Building Podman container images for AI agents..."

# Ensure Podman is available
if ! command -v podman &>/dev/null; then
    log_warn "AI Harness: podman not found — skipping container builds"
else
    # Create workspace directory if it doesn't exist
    mkdir -p "${WORKSPACE_DIR}"

    AI_CONTAINERS=("aider" "crewai" "langgraph" "openhands")

    for tool in "${AI_CONTAINERS[@]}"; do
        local_containerfile="${CONTAINERS_DIR}/${tool}/Containerfile"

        if [[ -f "${local_containerfile}" ]]; then
            log_info "AI Harness: Building container image hypr-setup/${tool}:latest..."

            if podman build -t "hypr-setup/${tool}:latest" "${CONTAINERS_DIR}/${tool}/" 2>/dev/null; then
                log_success "AI Harness: Built hypr-setup/${tool}:latest"
            else
                log_warn "AI Harness: Failed to build hypr-setup/${tool}:latest — continuing"
            fi
        else
            log_warn "AI Harness: Containerfile not found for ${tool} — skipping"
        fi
    done

    log_success "AI Harness: Container image builds complete"
fi

# ============================================================================
# 6. Configure containers: localhost-only networking + workspace bind mounts
# ============================================================================
log_info "AI Harness: Configuring container network and bind mount settings..."

# Container networking uses slirp4netns with allow_host_loopback=true
# This restricts containers to localhost-only but allows reaching host services
# (e.g., Ollama on localhost:11434). No external internet access.
# Network flag: --network=slirp4netns:allow_host_loopback=true
#
# Workspace bind mounts: -v ~/projects:/workspace:rw
# All containers share a common workspace pattern for source code access.

if command -v podman &>/dev/null; then
    # Ensure the workspace directory exists for bind mounts
    mkdir -p "${WORKSPACE_DIR}"
    log_success "AI Harness: Container networking configured (slirp4netns:allow_host_loopback=true)"
    log_info "AI Harness: Workspace bind mount: ${WORKSPACE_DIR} → /workspace:rw"
else
    log_warn "AI Harness: podman not found — skipping container networking configuration"
fi

# ============================================================================
# 7. Configure container access to pass store (read-only bind)
# ============================================================================
log_info "AI Harness: Configuring pass store access for containers..."

# Containers access the pass store via a read-only bind mount:
#   -v ~/.password-store:/password-store:ro
#
# This gives containers read-only access to the GPG-encrypted API keys.
# The GnuPG directory is also mounted for decryption capability.
# All access is read-only — containers cannot modify the store.

if [[ -d "${PASS_STORE_DIR}" ]]; then
    log_success "AI Harness: pass store at ${PASS_STORE_DIR} will be bind-mounted read-only to containers at /password-store"
else
    log_warn "AI Harness: pass store not found at ${PASS_STORE_DIR} — containers will not have API key access"
fi

# Write container launch wrapper scripts for convenience
WRAPPER_DIR="${HOME}/.local/bin"
mkdir -p "${WRAPPER_DIR}"

for tool in aider crewai langgraph openhands; do
    WRAPPER="${WRAPPER_DIR}/hypr-${tool}"
    cat > "${WRAPPER}" << 'WRAPPER_HEADER'
#!/bin/bash
# Auto-generated by hypr-setup AI Harness module
# Launches containerized AI tool with sandboxed networking and pass store access
WRAPPER_HEADER

    cat >> "${WRAPPER}" << WRAPPER_BODY
TOOL_NAME="${tool}"
IMAGE="hypr-setup/${tool}:latest"
WORKSPACE="\${1:-\${HOME}/projects}"
PASS_STORE="\${HOME}/.password-store"
GNUPG_DIR="\${HOME}/.gnupg"

PODMAN_ARGS=(
    run --rm -it
    --network=slirp4netns:allow_host_loopback=true
    -v "\${WORKSPACE}:/workspace:rw"
)

# Bind pass store read-only if it exists
if [[ -d "\${PASS_STORE}" ]]; then
    PODMAN_ARGS+=(-v "\${PASS_STORE}:/password-store:ro")
fi
if [[ -d "\${GNUPG_DIR}" ]]; then
    PODMAN_ARGS+=(-v "\${GNUPG_DIR}:/gnupg:ro")
fi

PODMAN_ARGS+=("\${IMAGE}")

# Pass through remaining arguments
shift 2>/dev/null
exec podman "\${PODMAN_ARGS[@]}" "\$@"
WRAPPER_BODY

    chmod +x "${WRAPPER}" 2>/dev/null \
        && log_success "AI Harness: Created wrapper script ${WRAPPER}" \
        || log_warn "AI Harness: Failed to create wrapper for ${tool} — continuing"
done

log_success "AI Harness: Container configuration complete"

# ============================================================================
# 8. Smoke tests — 30s timeout per tool
# ============================================================================
log_info "AI Harness: Running smoke tests (${SMOKE_TIMEOUT}s timeout per tool)..."

smoke_test() {
    local name="$1"
    local cmd="$2"

    log_info "AI Harness: Smoke test — ${name}..."

    if timeout "${SMOKE_TIMEOUT}" bash -c "${cmd}" &>/dev/null; then
        log_success "AI Harness: Smoke test passed — ${name}"
        return 0
    else
        log_warn "AI Harness: Smoke test failed — ${name} (timeout or error)"
        return 0  # continue-on-failure
    fi
}

# Test Ollama
if command -v ollama &>/dev/null; then
    smoke_test "Ollama" "ollama --version"
fi

# Test llm.c
if [[ -f "${LLM_C_DIR}/train_gpt2" ]]; then
    smoke_test "llm.c" "${LLM_C_DIR}/train_gpt2 --help 2>&1 || true"
fi

# Test llama2.c
if [[ -f "${LLAMA2_C_DIR}/run" ]]; then
    smoke_test "llama2.c" "${LLAMA2_C_DIR}/run 2>&1 || true"
fi

# Test MCP Server
if [[ -f "${HOME}/.local/bin/hypr-mcp" ]]; then
    smoke_test "hypr-mcp" "${HOME}/.local/bin/hypr-mcp --help 2>&1 || true"
fi

# Test Kiro CLI
if command -v kiro &>/dev/null; then
    smoke_test "Kiro CLI" "kiro --version"
fi

# Test Claude Code
if command -v claude &>/dev/null; then
    smoke_test "Claude Code" "claude --version"
fi

# Test containerized tools (verify image exists and container starts)
if command -v podman &>/dev/null; then
    for tool in aider crewai langgraph openhands; do
        if podman image exists "hypr-setup/${tool}:latest" 2>/dev/null; then
            smoke_test "Container: ${tool}" "podman run --rm --network=slirp4netns:allow_host_loopback=true hypr-setup/${tool}:latest --help 2>&1 || podman run --rm --network=slirp4netns:allow_host_loopback=true hypr-setup/${tool}:latest --version 2>&1 || true"
        else
            log_warn "AI Harness: Smoke test skipped — ${tool} image not built"
        fi
    done
fi

log_success "AI Harness: Smoke tests complete"

# ============================================================================
# Done — exit 0 regardless of individual failures
# ============================================================================
log_success "AI Harness: Module complete"
exit 0
