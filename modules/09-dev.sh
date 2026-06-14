#!/bin/bash
#
# Hypr-Setup — Module 09: Developer Environment
#
# Provisions the complete developer toolchain:
#   1. mise: Language version manager (Node.js, Python, Go, Rust, Java)
#   2. Docker + Docker Compose: Rootless container runtime
#   3. Podman: Rootless container management
#   4. Kubernetes tools: kubectl, k9s, helm
#   5. Infrastructure tools: Terraform, Ansible, Act
#   6. Cloud CLIs: AWS CLI, Supabase CLI, PocketBase
#   7. Git configuration: delta diff pager + GPG commit signing
#   8. SSH key generation: ed25519 (if missing)
#   9. Docker rootless verification: test container run
#
# Uses install_or_skip for continue-on-failure pattern.
# Exit 0 even if individual tools fail.
#
# Requirements: 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9, 9.10, 9.11
#

# ============================================================================
# 1. mise — Language version manager
# ============================================================================
log_info "Dev: Installing mise language version manager..."

install_or_skip "mise"

# Configure mise with global language plugins
if command -v mise &>/dev/null; then
    log_info "Dev: Configuring mise with Node.js, Python, Go, Rust, Java..."

    mise use --global node@lts 2>/dev/null \
        && log_success "Dev: mise — Node.js LTS activated" \
        || log_warn "Dev: mise — Failed to activate Node.js LTS — continuing"

    mise use --global python@3 2>/dev/null \
        && log_success "Dev: mise — Python 3 activated" \
        || log_warn "Dev: mise — Failed to activate Python 3 — continuing"

    mise use --global go@latest 2>/dev/null \
        && log_success "Dev: mise — Go latest activated" \
        || log_warn "Dev: mise — Failed to activate Go — continuing"

    mise use --global rust@latest 2>/dev/null \
        && log_success "Dev: mise — Rust latest activated" \
        || log_warn "Dev: mise — Failed to activate Rust — continuing"

    mise use --global java@lts 2>/dev/null \
        && log_success "Dev: mise — Java LTS activated" \
        || log_warn "Dev: mise — Failed to activate Java LTS — continuing"

    log_success "Dev: mise configuration complete"
else
    log_warn "Dev: mise not found after install — skipping language setup"
fi

# ============================================================================
# 2. Docker + Docker Compose — Rootless mode
# ============================================================================
log_info "Dev: Installing Docker and Docker Compose..."

install_or_skip "docker"
install_or_skip "docker-compose"
install_or_skip "docker-buildx"

# Configure rootless Docker
log_info "Dev: Configuring rootless Docker mode..."

if command -v dockerd-rootless-setuptool.sh &>/dev/null; then
    if dockerd-rootless-setuptool.sh install 2>/dev/null; then
        log_success "Dev: Rootless Docker configured"
    else
        log_warn "Dev: Rootless Docker setup failed — continuing"
    fi
else
    # Ensure uidmap is installed (required for rootless)
    install_or_skip "uidmap"
    install_or_skip "fuse-overlayfs"

    if command -v dockerd-rootless-setuptool.sh &>/dev/null; then
        if dockerd-rootless-setuptool.sh install 2>/dev/null; then
            log_success "Dev: Rootless Docker configured"
        else
            log_warn "Dev: Rootless Docker setup failed — continuing"
        fi
    else
        log_warn "Dev: dockerd-rootless-setuptool.sh not found — rootless Docker not configured"
    fi
fi

# Enable Docker socket for current user
if command -v systemctl &>/dev/null; then
    systemctl --user enable docker.service 2>/dev/null \
        && log_success "Dev: Docker user service enabled" \
        || log_warn "Dev: Failed to enable Docker user service — continuing"
fi

# ============================================================================
# 3. Podman — Rootless container management
# ============================================================================
log_info "Dev: Installing Podman..."

install_or_skip "podman"
install_or_skip "podman-compose"
install_or_skip "buildah"
install_or_skip "skopeo"

log_success "Dev: Podman group complete"

# ============================================================================
# 4. Kubernetes tools
# ============================================================================
log_info "Dev: Installing Kubernetes tools..."

install_or_skip "kubectl"
install_or_skip "k9s"
install_or_skip "helm"

log_success "Dev: Kubernetes tools complete"

# ============================================================================
# 5. Infrastructure tools
# ============================================================================
log_info "Dev: Installing infrastructure tools..."

install_or_skip "terraform"
install_or_skip "ansible"
install_or_skip "act"

log_success "Dev: Infrastructure tools complete"

# ============================================================================
# 6. Cloud CLI tools
# ============================================================================
log_info "Dev: Installing cloud CLI tools..."

install_or_skip "aws-cli-v2"
install_or_skip "supabase-bin"
install_or_skip "pocketbase-bin"

log_success "Dev: Cloud CLI tools complete"

# ============================================================================
# 7. Git configuration — delta pager + GPG commit signing
# ============================================================================
log_info "Dev: Configuring Git with delta and GPG signing..."

# Set delta as the default diff pager
if command -v delta &>/dev/null; then
    git config --global core.pager delta \
        && log_success "Dev: Git pager set to delta" \
        || log_warn "Dev: Failed to set git pager — continuing"

    # Configure delta settings for better output
    git config --global interactive.diffFilter "delta --color-only" 2>/dev/null
    git config --global delta.navigate true 2>/dev/null
    git config --global delta.side-by-side true 2>/dev/null
    git config --global merge.conflictstyle diff3 2>/dev/null
    git config --global diff.colorMoved default 2>/dev/null
else
    log_warn "Dev: delta not found — skipping git pager configuration"
fi

# Enable GPG commit signing
git config --global commit.gpgsign true \
    && log_success "Dev: GPG commit signing enabled" \
    || log_warn "Dev: Failed to enable GPG signing — continuing"

# Detect and set GPG key if available
if command -v gpg &>/dev/null; then
    GPG_KEY_ID=$(gpg --list-secret-keys --keyid-format long 2>/dev/null | grep -m1 'sec' | awk '{print $2}' | cut -d'/' -f2)
    if [[ -n "${GPG_KEY_ID}" ]]; then
        git config --global user.signingkey "${GPG_KEY_ID}" \
            && log_success "Dev: Git signing key set to ${GPG_KEY_ID}" \
            || log_warn "Dev: Failed to set signing key — continuing"
    else
        log_warn "Dev: No GPG secret key found — commit signing enabled but no key configured"
    fi
else
    log_warn "Dev: gpg not found — signing enabled but key detection skipped"
fi

log_success "Dev: Git configuration complete"

# ============================================================================
# 8. SSH key generation — ed25519 (if missing)
# ============================================================================
log_info "Dev: Checking SSH key..."

if ! [ -f ~/.ssh/id_ed25519 ]; then
    log_info "Dev: No ed25519 SSH key found — generating..."
    mkdir -p ~/.ssh
    chmod 700 ~/.ssh

    if ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N "" -q; then
        chmod 600 ~/.ssh/id_ed25519
        chmod 644 ~/.ssh/id_ed25519.pub
        log_success "Dev: SSH ed25519 key pair generated at ~/.ssh/id_ed25519"
    else
        log_warn "Dev: Failed to generate SSH key — continuing"
    fi
else
    log_info "Dev: SSH ed25519 key already exists — skipping generation"
fi

# ============================================================================
# 9. Verify rootless Docker — test container
# ============================================================================
log_info "Dev: Verifying rootless Docker with test container..."

if command -v docker &>/dev/null; then
    if docker run --rm hello-world &>/dev/null; then
        log_success "Dev: Rootless Docker verification passed (hello-world ran successfully)"
    else
        log_warn "Dev: Rootless Docker verification failed — Docker may require 'systemctl --user start docker' or a re-login"
        log_warn "Dev: Remediation: run 'systemctl --user enable --now docker.service' and re-login"
    fi
else
    log_warn "Dev: docker command not found — skipping rootless verification"
fi

# ============================================================================
# Done — exit 0 regardless of individual failures
# ============================================================================
log_success "Dev: Module complete"
exit 0
