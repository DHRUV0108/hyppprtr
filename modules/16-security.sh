#!/bin/bash
#
# Hypr-Setup — Module 16: Security Layer (Zero-Trust)
#
# Provisions the zero-trust security posture:
#   1. Install AppArmor and add kernel boot parameters
#   2. Deploy AppArmor profiles for browsers and AI agents
#   3. Deploy Firejail profiles for browsers and AI tools
#   4. Configure rootless Podman as default container runtime
#   5. Install and configure firewalld with default-deny policy
#   6. Deploy firewalld zone and service definitions
#   7. Apply AppArmor profiles to AI containers (localhost networking)
#   8. Verify profiles loaded in enforcing mode, firewalld active
#
# Uses install_or_skip for continue-on-failure pattern.
# Exit 0 even if individual components fail.
#
# Requirements: 16.1, 16.2, 16.3, 16.4, 16.5, 16.6, 16.7, 8.6, 10.7, 10.8
#

# ============================================================================
# Constants
# ============================================================================
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_SECURITY_DIR="${SCRIPT_DIR}/config/security"
APPARMOR_SRC="${CONFIG_SECURITY_DIR}/apparmor"
FIREJAIL_SRC="${CONFIG_SECURITY_DIR}/firejail"
FIREWALLD_SRC="${CONFIG_SECURITY_DIR}/firewalld"
APPARMOR_DEST="/etc/apparmor.d"
FIREJAIL_DEST="/etc/firejail"
FIREWALLD_SERVICES_DEST="/etc/firewalld/services"
FIREWALLD_ZONES_DEST="/etc/firewalld/zones"

# ============================================================================
# 1. Install AppArmor and add kernel boot parameters
# ============================================================================
log_info "Security: Installing AppArmor..."

install_or_skip "apparmor"
install_or_skip "apparmor-utils"

# Add kernel boot parameters for AppArmor
log_info "Security: Configuring kernel boot parameters for AppArmor..."

APPARMOR_PARAMS="apparmor=1 security=apparmor"

# Detect bootloader and add parameters accordingly
if [[ -f /etc/default/grub ]]; then
    # GRUB bootloader
    if grep -q "apparmor=1" /etc/default/grub 2>/dev/null; then
        log_info "Security: AppArmor kernel params already present in GRUB — skipping"
    else
        # Append apparmor params to GRUB_CMDLINE_LINUX
        if sudo sed -i "s/^GRUB_CMDLINE_LINUX=\"\(.*\)\"/GRUB_CMDLINE_LINUX=\"\1 ${APPARMOR_PARAMS}\"/" /etc/default/grub 2>/dev/null; then
            # Regenerate GRUB config
            if sudo grub-mkconfig -o /boot/grub/grub.cfg 2>/dev/null; then
                log_success "Security: AppArmor kernel params added to GRUB"
            else
                log_warn "Security: Failed to regenerate GRUB config — continuing"
            fi
        else
            log_warn "Security: Failed to update /etc/default/grub — continuing"
        fi
    fi
elif [[ -d /boot/loader/entries ]]; then
    # systemd-boot bootloader
    BOOT_ENTRIES=(/boot/loader/entries/*.conf)
    if [[ ${#BOOT_ENTRIES[@]} -gt 0 ]]; then
        PARAMS_ADDED=false
        for entry in "${BOOT_ENTRIES[@]}"; do
            if [[ -f "${entry}" ]]; then
                if grep -q "apparmor=1" "${entry}" 2>/dev/null; then
                    log_info "Security: AppArmor params already in ${entry} — skipping"
                else
                    if sudo sed -i "/^options/s/$/ ${APPARMOR_PARAMS}/" "${entry}" 2>/dev/null; then
                        PARAMS_ADDED=true
                    fi
                fi
            fi
        done
        if [[ "${PARAMS_ADDED}" == "true" ]]; then
            log_success "Security: AppArmor kernel params added to systemd-boot entries"
        fi
    else
        log_warn "Security: No systemd-boot entries found — skipping kernel param configuration"
    fi
else
    log_warn "Security: Neither GRUB nor systemd-boot detected — kernel params not configured (add 'apparmor=1 security=apparmor' manually)"
fi

# Enable and start AppArmor service
if systemctl is-enabled apparmor.service &>/dev/null; then
    log_info "Security: AppArmor service already enabled"
else
    if sudo systemctl enable --now apparmor.service 2>/dev/null; then
        log_success "Security: AppArmor service enabled and started"
    else
        log_warn "Security: Failed to enable AppArmor service — continuing"
    fi
fi

log_success "Security: AppArmor installation complete"

# ============================================================================
# 2. Deploy AppArmor profiles for browsers and AI agents
# ============================================================================
log_info "Security: Deploying AppArmor profiles..."

if [[ -d "${APPARMOR_SRC}" ]]; then
    for profile in "${APPARMOR_SRC}"/*; do
        if [[ -f "${profile}" ]]; then
            profile_name="$(basename "${profile}")"
            dest_path="${APPARMOR_DEST}/${profile_name}"

            if [[ -f "${dest_path}" ]]; then
                # Check if profile differs from source
                if diff -q "${profile}" "${dest_path}" &>/dev/null; then
                    log_info "Security: AppArmor profile '${profile_name}' already deployed — skipping"
                    continue
                fi
            fi

            if sudo cp "${profile}" "${dest_path}" 2>/dev/null; then
                log_success "Security: Deployed AppArmor profile '${profile_name}'"
            else
                log_warn "Security: Failed to deploy AppArmor profile '${profile_name}' — continuing"
            fi
        fi
    done
else
    log_warn "Security: AppArmor profiles source directory not found at ${APPARMOR_SRC} — skipping"
fi

# Reload AppArmor profiles
if command -v apparmor_parser &>/dev/null; then
    if sudo apparmor_parser -r "${APPARMOR_DEST}" 2>/dev/null; then
        log_success "Security: AppArmor profiles reloaded"
    else
        log_warn "Security: Failed to reload AppArmor profiles — continuing"
    fi
fi

log_success "Security: AppArmor profile deployment complete"

# ============================================================================
# 3. Deploy Firejail profiles for browsers and AI tools
# ============================================================================
log_info "Security: Installing and configuring Firejail..."

install_or_skip "firejail"

if [[ -d "${FIREJAIL_SRC}" ]]; then
    for profile in "${FIREJAIL_SRC}"/*; do
        if [[ -f "${profile}" ]]; then
            profile_name="$(basename "${profile}")"
            dest_path="${FIREJAIL_DEST}/${profile_name}"

            if [[ -f "${dest_path}" ]]; then
                if diff -q "${profile}" "${dest_path}" &>/dev/null; then
                    log_info "Security: Firejail profile '${profile_name}' already deployed — skipping"
                    continue
                fi
            fi

            if sudo cp "${profile}" "${dest_path}" 2>/dev/null; then
                log_success "Security: Deployed Firejail profile '${profile_name}'"
            else
                log_warn "Security: Failed to deploy Firejail profile '${profile_name}' — continuing"
            fi
        fi
    done
else
    log_warn "Security: Firejail profiles source directory not found at ${FIREJAIL_SRC} — skipping"
fi

log_success "Security: Firejail configuration complete"

# ============================================================================
# 4. Configure rootless Podman as default container runtime
# ============================================================================
log_info "Security: Configuring rootless Podman..."

install_or_skip "podman"
install_or_skip "slirp4netns"
install_or_skip "fuse-overlayfs"

# Ensure subuid/subgid entries exist for the current user
CURRENT_USER="$(whoami)"

if grep -q "^${CURRENT_USER}:" /etc/subuid 2>/dev/null; then
    log_info "Security: subuid entry for ${CURRENT_USER} already exists"
else
    if sudo usermod --add-subuids 100000-165535 "${CURRENT_USER}" 2>/dev/null; then
        log_success "Security: Added subuid range for ${CURRENT_USER}"
    else
        log_warn "Security: Failed to configure subuid for ${CURRENT_USER} — continuing"
    fi
fi

if grep -q "^${CURRENT_USER}:" /etc/subgid 2>/dev/null; then
    log_info "Security: subgid entry for ${CURRENT_USER} already exists"
else
    if sudo usermod --add-subgids 100000-165535 "${CURRENT_USER}" 2>/dev/null; then
        log_success "Security: Added subgid range for ${CURRENT_USER}"
    else
        log_warn "Security: Failed to configure subgid for ${CURRENT_USER} — continuing"
    fi
fi

# Ensure Podman socket is enabled for the user
if systemctl --user is-enabled podman.socket &>/dev/null 2>&1; then
    log_info "Security: Podman user socket already enabled"
else
    if systemctl --user enable podman.socket 2>/dev/null; then
        log_success "Security: Podman user socket enabled"
    else
        log_warn "Security: Failed to enable Podman user socket — continuing"
    fi
fi

# Configure Podman to use rootless storage
PODMAN_STORAGE_CONF="${HOME}/.config/containers/storage.conf"
if [[ -f "${PODMAN_STORAGE_CONF}" ]]; then
    log_info "Security: Podman storage config already exists — skipping"
else
    mkdir -p "${HOME}/.config/containers"
    cat > "${PODMAN_STORAGE_CONF}" << 'EOF'
[storage]
driver = "overlay"

[storage.options.overlay]
mount_program = "/usr/bin/fuse-overlayfs"
EOF
    log_success "Security: Created rootless Podman storage config"
fi

log_success "Security: Rootless Podman configuration complete"

# ============================================================================
# 5. Install and configure firewalld with default-deny policy
# ============================================================================
log_info "Security: Installing and configuring firewalld..."

install_or_skip "firewalld"

# Enable and start firewalld
if systemctl is-active firewalld.service &>/dev/null; then
    log_info "Security: firewalld already active"
else
    if sudo systemctl enable --now firewalld.service 2>/dev/null; then
        log_success "Security: firewalld service enabled and started"
    else
        log_warn "Security: Failed to start firewalld — continuing"
    fi
fi

# ============================================================================
# 6. Deploy firewalld zone and service definitions
# ============================================================================
log_info "Security: Deploying firewalld zone and service definitions..."

# Deploy service definitions
if [[ -d "${FIREWALLD_SRC}/services" ]]; then
    sudo mkdir -p "${FIREWALLD_SERVICES_DEST}" 2>/dev/null
    for service_file in "${FIREWALLD_SRC}/services"/*.xml; do
        if [[ -f "${service_file}" ]]; then
            service_name="$(basename "${service_file}")"
            dest_path="${FIREWALLD_SERVICES_DEST}/${service_name}"

            if [[ -f "${dest_path}" ]]; then
                if diff -q "${service_file}" "${dest_path}" &>/dev/null; then
                    log_info "Security: firewalld service '${service_name}' already deployed — skipping"
                    continue
                fi
            fi

            if sudo cp "${service_file}" "${dest_path}" 2>/dev/null; then
                log_success "Security: Deployed firewalld service '${service_name}'"
            else
                log_warn "Security: Failed to deploy firewalld service '${service_name}' — continuing"
            fi
        fi
    done
else
    log_warn "Security: firewalld services source directory not found — skipping"
fi

# Deploy zone definitions
if [[ -d "${FIREWALLD_SRC}/zones" ]]; then
    sudo mkdir -p "${FIREWALLD_ZONES_DEST}" 2>/dev/null
    for zone_file in "${FIREWALLD_SRC}/zones"/*.xml; do
        if [[ -f "${zone_file}" ]]; then
            zone_name="$(basename "${zone_file}")"
            dest_path="${FIREWALLD_ZONES_DEST}/${zone_name}"

            if [[ -f "${dest_path}" ]]; then
                if diff -q "${zone_file}" "${dest_path}" &>/dev/null; then
                    log_info "Security: firewalld zone '${zone_name}' already deployed — skipping"
                    continue
                fi
            fi

            if sudo cp "${zone_file}" "${dest_path}" 2>/dev/null; then
                log_success "Security: Deployed firewalld zone '${zone_name}'"
            else
                log_warn "Security: Failed to deploy firewalld zone '${zone_name}' — continuing"
            fi
        fi
    done
else
    log_warn "Security: firewalld zones source directory not found — skipping"
fi

# Reload firewalld to pick up new definitions
if command -v firewall-cmd &>/dev/null; then
    if sudo firewall-cmd --reload 2>/dev/null; then
        log_success "Security: firewalld configuration reloaded"
    else
        log_warn "Security: Failed to reload firewalld — continuing"
    fi

    # Set default zone to hypr-setup (DROP policy)
    if sudo firewall-cmd --set-default-zone=hypr-setup 2>/dev/null; then
        log_success "Security: Default firewall zone set to 'hypr-setup' (DROP policy)"
    else
        # Fallback: set default zone to drop and add services manually
        log_warn "Security: Custom zone not available — falling back to 'drop' zone"
        if sudo firewall-cmd --set-default-zone=drop 2>/dev/null; then
            log_success "Security: Default zone set to 'drop'"

            # Add essential outbound services
            sudo firewall-cmd --permanent --zone=drop --add-service=dns 2>/dev/null \
                && log_success "Security: Added DNS service to drop zone"
            sudo firewall-cmd --permanent --zone=drop --add-service=http 2>/dev/null \
                && log_success "Security: Added HTTP service to drop zone"
            sudo firewall-cmd --permanent --zone=drop --add-service=https 2>/dev/null \
                && log_success "Security: Added HTTPS service to drop zone"
            sudo firewall-cmd --permanent --zone=drop --add-service=ssh 2>/dev/null \
                && log_success "Security: Added SSH service to drop zone"

            sudo firewall-cmd --reload 2>/dev/null
        else
            log_warn "Security: Failed to set default-deny zone — continuing"
        fi
    fi
else
    log_warn "Security: firewall-cmd not found — skipping zone configuration"
fi

log_success "Security: firewalld configuration complete"

# ============================================================================
# 7. Apply AppArmor profiles to AI containers (localhost networking)
# ============================================================================
log_info "Security: Applying AppArmor profiles in enforcing mode..."

if command -v aa-enforce &>/dev/null; then
    # Enforce all deployed profiles
    APPARMOR_PROFILES=(
        "usr.bin.zen-browser"
        "usr.bin.thorium"
        "usr.bin.claude"
        "usr.bin.kiro"
        "podman-ai-agent"
    )

    for profile in "${APPARMOR_PROFILES[@]}"; do
        profile_path="${APPARMOR_DEST}/${profile}"
        if [[ -f "${profile_path}" ]]; then
            if sudo aa-enforce "${profile_path}" 2>/dev/null; then
                log_success "Security: Enforced AppArmor profile '${profile}'"
            else
                log_warn "Security: Failed to enforce profile '${profile}' — continuing"
            fi
        else
            log_info "Security: Profile '${profile}' not found at ${profile_path} — skipping"
        fi
    done
else
    log_warn "Security: aa-enforce not found — cannot enforce profiles"
fi

# Configure AppArmor violation logging
APPARMOR_LOG_DIR="/var/log/apparmor"
if [[ ! -d "${APPARMOR_LOG_DIR}" ]]; then
    if sudo mkdir -p "${APPARMOR_LOG_DIR}" 2>/dev/null; then
        log_success "Security: Created AppArmor violation log directory"
    else
        log_warn "Security: Failed to create ${APPARMOR_LOG_DIR} — continuing"
    fi
fi

# Ensure audit daemon logs AppArmor violations
if command -v auditctl &>/dev/null; then
    log_info "Security: Audit subsystem available for AppArmor violation logging"
else
    install_or_skip "audit"
    if sudo systemctl enable --now auditd.service 2>/dev/null; then
        log_success "Security: Audit daemon enabled for AppArmor logging"
    else
        log_warn "Security: Failed to enable audit daemon — continuing"
    fi
fi

log_success "Security: AppArmor enforcement complete"

# ============================================================================
# 8. Verify profiles loaded in enforcing mode, firewalld active
# ============================================================================
log_info "Security: Running verification checks..."

VERIFY_PASS=true

# Verify AppArmor status
if command -v aa-status &>/dev/null; then
    AA_OUTPUT=$(sudo aa-status 2>/dev/null)
    if [[ $? -eq 0 ]]; then
        ENFORCE_COUNT=$(echo "${AA_OUTPUT}" | grep -c "enforce" 2>/dev/null || echo "0")
        if [[ ${ENFORCE_COUNT} -gt 0 ]]; then
            log_success "Security: AppArmor active — ${ENFORCE_COUNT} profiles in enforce mode"
        else
            log_warn "Security: AppArmor running but no profiles in enforce mode"
            VERIFY_PASS=false
        fi
    else
        log_warn "Security: aa-status failed — AppArmor may not be loaded (requires reboot for kernel params)"
        VERIFY_PASS=false
    fi
else
    log_warn "Security: aa-status not found — cannot verify AppArmor"
    VERIFY_PASS=false
fi

# Verify firewalld status
if command -v firewall-cmd &>/dev/null; then
    if sudo firewall-cmd --state 2>/dev/null | grep -q "running"; then
        DEFAULT_ZONE=$(sudo firewall-cmd --get-default-zone 2>/dev/null)
        log_success "Security: firewalld running — default zone: ${DEFAULT_ZONE}"
    else
        log_warn "Security: firewalld is not running"
        VERIFY_PASS=false
    fi
else
    log_warn "Security: firewall-cmd not found — cannot verify firewall state"
    VERIFY_PASS=false
fi

# Verify rootless Podman
if command -v podman &>/dev/null; then
    if podman info --format '{{.Host.Security.Rootless}}' 2>/dev/null | grep -q "true"; then
        log_success "Security: Podman running in rootless mode"
    else
        log_info "Security: Podman rootless mode verification inconclusive (may need new login session)"
    fi
else
    log_warn "Security: Podman not found — cannot verify rootless mode"
fi

# Summary
if [[ "${VERIFY_PASS}" == "true" ]]; then
    log_success "Security: All verification checks passed"
else
    log_warn "Security: Some verification checks failed — review warnings above (some may require reboot)"
fi

# ============================================================================
# Done — exit 0 regardless of individual failures
# ============================================================================
log_success "Security: Module complete"
exit 0
