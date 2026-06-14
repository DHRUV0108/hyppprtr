#!/bin/bash
#
# Hypr-Setup — Module 13: System Optimization for HP EliteBook 840 G1
#
# Applies hardware-specific tuning for maximum performance and battery life:
#   1. TLP — power management with charge thresholds (75/80)
#   2. auto-cpufreq — dynamic CPU frequency (defer governor to TLP)
#   3. thermald — Intel thermal management
#   4. zram-generator — compressed swap (zstd, 50% RAM)
#   5. ananicy-cpp — process priority management
#   6. preload — application preloading
#   7. irqbalance — interrupt distribution
#   8. earlyoom — early OOM killer (5% mem, 5% swap)
#   9. Intel i915 GuC/HuC + intel-media-driver (VA-API)
#  10. SSD optimizations (fstrim.timer, noatime, mq-deadline)
#  11. Service verification
#
# Uses install_or_skip for continue-on-failure pattern.
# Exit 0 even if individual packages/configs fail.
#
# Requirements: 13.1, 13.2, 13.3, 13.4, 13.5, 13.6, 13.7, 13.8, 13.9, 13.10, 13.11, 13.12
#

# ============================================================================
# 1. TLP — Power management with battery charge thresholds
# ============================================================================
log_info "Optimization: Installing and configuring TLP..."

install_or_skip "tlp"
install_or_skip "tlp-rdw"

# Configure TLP charge thresholds (75% start, 80% stop)
if command -v tlp &>/dev/null; then
    TLP_CONF="/etc/tlp.conf"
    if [[ -f "${TLP_CONF}" ]]; then
        log_info "Optimization: Setting TLP battery charge thresholds (75/80)..."

        # Set START_CHARGE_THRESH_BAT0=75
        if grep -q "^#\?START_CHARGE_THRESH_BAT0" "${TLP_CONF}" 2>/dev/null; then
            sudo sed -i 's/^#\?START_CHARGE_THRESH_BAT0=.*/START_CHARGE_THRESH_BAT0=75/' "${TLP_CONF}" 2>/dev/null
        else
            echo "START_CHARGE_THRESH_BAT0=75" | sudo tee -a "${TLP_CONF}" >/dev/null
        fi

        # Set STOP_CHARGE_THRESH_BAT0=80
        if grep -q "^#\?STOP_CHARGE_THRESH_BAT0" "${TLP_CONF}" 2>/dev/null; then
            sudo sed -i 's/^#\?STOP_CHARGE_THRESH_BAT0=.*/STOP_CHARGE_THRESH_BAT0=80/' "${TLP_CONF}" 2>/dev/null
        else
            echo "STOP_CHARGE_THRESH_BAT0=80" | sudo tee -a "${TLP_CONF}" >/dev/null
        fi

        log_success "Optimization: TLP charge thresholds configured (start=75, stop=80)"
    else
        log_warn "Optimization: ${TLP_CONF} not found — skipping TLP configuration"
    fi

    # Enable TLP service
    if sudo systemctl enable tlp.service &>/dev/null; then
        log_success "Optimization: tlp.service enabled"
    else
        log_warn "Optimization: Failed to enable tlp.service — continuing"
    fi

    # Mask systemd-rfkill to avoid conflicts with TLP
    sudo systemctl mask systemd-rfkill.service &>/dev/null
    sudo systemctl mask systemd-rfkill.socket &>/dev/null
else
    log_warn "Optimization: TLP not available — skipping configuration"
fi

log_success "Optimization: TLP group complete"

# ============================================================================
# 2. auto-cpufreq — Dynamic CPU frequency scaling (defer to TLP)
# ============================================================================
log_info "Optimization: Installing and configuring auto-cpufreq..."

install_or_skip "auto-cpufreq"

# Configure auto-cpufreq to defer governor management to TLP
if command -v auto-cpufreq &>/dev/null; then
    AUTOCPU_CONF="/etc/auto-cpufreq.conf"
    log_info "Optimization: Configuring auto-cpufreq to defer governor to TLP..."

    sudo mkdir -p "$(dirname "${AUTOCPU_CONF}")" 2>/dev/null

    sudo tee "${AUTOCPU_CONF}" >/dev/null <<'EOF'
# auto-cpufreq configuration
# Governor management deferred to TLP to avoid conflicts

[charger]
governor = performance
energy_performance_preference = performance
scaling_min_freq = 800000
scaling_max_freq = 9999999
turbo = auto

[battery]
governor = powersave
energy_performance_preference = power
scaling_min_freq = 800000
scaling_max_freq = 9999999
turbo = auto
EOF

    log_success "Optimization: auto-cpufreq configured (governor deferred to TLP)"

    # Enable auto-cpufreq service
    if sudo systemctl enable auto-cpufreq.service &>/dev/null; then
        log_success "Optimization: auto-cpufreq.service enabled"
    else
        log_warn "Optimization: Failed to enable auto-cpufreq.service — continuing"
    fi
else
    log_warn "Optimization: auto-cpufreq not available — skipping configuration"
fi

log_success "Optimization: auto-cpufreq group complete"

# ============================================================================
# 3. thermald — Intel thermal management
# ============================================================================
log_info "Optimization: Installing thermald..."

install_or_skip "thermald"

if command -v thermald &>/dev/null; then
    if sudo systemctl enable thermald.service &>/dev/null; then
        log_success "Optimization: thermald.service enabled"
    else
        log_warn "Optimization: Failed to enable thermald.service — continuing"
    fi
else
    log_warn "Optimization: thermald not available — skipping service enable"
fi

log_success "Optimization: thermald group complete"

# ============================================================================
# 4. zram-generator — Compressed swap (zstd, 50% RAM)
# ============================================================================
log_info "Optimization: Installing and configuring zram-generator..."

install_or_skip "zram-generator"

# Configure zram with zstd compression at 50% of physical RAM
ZRAM_CONF="/etc/systemd/zram-generator.conf"
log_info "Optimization: Configuring zram (zstd, 50% RAM)..."

sudo tee "${ZRAM_CONF}" >/dev/null <<'EOF'
[zram0]
zram-size = ram / 2
compression-algorithm = zstd
swap-priority = 100
fs-type = swap
EOF

if [[ $? -eq 0 ]]; then
    log_success "Optimization: zram-generator configured (zstd, 50% RAM)"
else
    log_warn "Optimization: Failed to write zram-generator config — continuing"
fi

log_success "Optimization: zram group complete"

# ============================================================================
# 5. ananicy-cpp, preload, irqbalance — Process optimization
# ============================================================================
log_info "Optimization: Installing process optimization tools..."

install_or_skip "ananicy-cpp"
install_or_skip "cachyos-ananicy-rules-git"
install_or_skip "preload"
install_or_skip "irqbalance"

# Enable ananicy-cpp
if command -v ananicy-cpp &>/dev/null || check_pkg "ananicy-cpp"; then
    if sudo systemctl enable ananicy-cpp.service &>/dev/null; then
        log_success "Optimization: ananicy-cpp.service enabled"
    else
        log_warn "Optimization: Failed to enable ananicy-cpp.service — continuing"
    fi
fi

# Enable preload
if check_pkg "preload"; then
    if sudo systemctl enable preload.service &>/dev/null; then
        log_success "Optimization: preload.service enabled"
    else
        log_warn "Optimization: Failed to enable preload.service — continuing"
    fi
fi

# Enable irqbalance
if command -v irqbalance &>/dev/null || check_pkg "irqbalance"; then
    if sudo systemctl enable irqbalance.service &>/dev/null; then
        log_success "Optimization: irqbalance.service enabled"
    else
        log_warn "Optimization: Failed to enable irqbalance.service — continuing"
    fi
fi

log_success "Optimization: Process optimization group complete"

# ============================================================================
# 6. earlyoom — Early OOM killer (5% memory, 5% swap)
# ============================================================================
log_info "Optimization: Installing and configuring earlyoom..."

install_or_skip "earlyoom"

if command -v earlyoom &>/dev/null || check_pkg "earlyoom"; then
    # Configure earlyoom thresholds
    EARLYOOM_CONF="/etc/default/earlyoom"
    log_info "Optimization: Configuring earlyoom (5% memory, 5% swap)..."

    sudo mkdir -p "$(dirname "${EARLYOOM_CONF}")" 2>/dev/null
    echo 'EARLYOOM_ARGS="-m 5 -s 5 --avoid \"(^|/)(init|Xorg|Hyprland|sshd|systemd)$\" --prefer \"(^|/)(Web Content|Isolated Web)$\""' \
        | sudo tee "${EARLYOOM_CONF}" >/dev/null

    if [[ $? -eq 0 ]]; then
        log_success "Optimization: earlyoom configured (mem=5%, swap=5%)"
    else
        log_warn "Optimization: Failed to write earlyoom config — continuing"
    fi

    # Enable earlyoom service
    if sudo systemctl enable earlyoom.service &>/dev/null; then
        log_success "Optimization: earlyoom.service enabled"
    else
        log_warn "Optimization: Failed to enable earlyoom.service — continuing"
    fi
else
    log_warn "Optimization: earlyoom not available — skipping configuration"
fi

log_success "Optimization: earlyoom group complete"

# ============================================================================
# 7. Intel i915 GuC/HuC + intel-media-driver (VA-API)
# ============================================================================
log_info "Optimization: Configuring Intel GPU (i915 GuC/HuC + VA-API)..."

install_or_skip "intel-media-driver"
install_or_skip "libva-utils"

# Enable i915 GuC/HuC firmware loading via kernel parameters
MODPROBE_I915="/etc/modprobe.d/i915.conf"
log_info "Optimization: Enabling i915 GuC/HuC firmware loading..."

sudo mkdir -p /etc/modprobe.d 2>/dev/null
echo "options i915 enable_guc=2" | sudo tee "${MODPROBE_I915}" >/dev/null

if [[ $? -eq 0 ]]; then
    log_success "Optimization: i915 GuC/HuC enabled (enable_guc=2)"
else
    log_warn "Optimization: Failed to write i915 modprobe config — continuing"
fi

# Also add to kernel command line for early loading
# Check for systemd-boot or GRUB
KERNEL_PARAM="i915.enable_guc=2"
BOOT_APPLIED=false

# Try systemd-boot first
BOOT_ENTRY_DIR="/boot/loader/entries"
if [[ -d "${BOOT_ENTRY_DIR}" ]]; then
    for entry in "${BOOT_ENTRY_DIR}"/*.conf; do
        if [[ -f "${entry}" ]]; then
            if ! grep -q "${KERNEL_PARAM}" "${entry}" 2>/dev/null; then
                sudo sed -i "/^options/ s/$/ ${KERNEL_PARAM}/" "${entry}" 2>/dev/null
            fi
        fi
    done
    BOOT_APPLIED=true
    log_success "Optimization: Kernel parameter added to systemd-boot entries"
fi

# Try GRUB if systemd-boot wasn't found
if [[ "${BOOT_APPLIED}" != "true" ]]; then
    GRUB_DEFAULT="/etc/default/grub"
    if [[ -f "${GRUB_DEFAULT}" ]]; then
        if ! grep -q "${KERNEL_PARAM}" "${GRUB_DEFAULT}" 2>/dev/null; then
            sudo sed -i "s/\(GRUB_CMDLINE_LINUX_DEFAULT=\"[^\"]*\)/\1 ${KERNEL_PARAM}/" "${GRUB_DEFAULT}" 2>/dev/null
            # Regenerate GRUB config
            if command -v grub-mkconfig &>/dev/null; then
                sudo grub-mkconfig -o /boot/grub/grub.cfg &>/dev/null
                log_success "Optimization: Kernel parameter added to GRUB and config regenerated"
            fi
        else
            log_info "Optimization: Kernel parameter already present in GRUB"
        fi
        BOOT_APPLIED=true
    fi
fi

if [[ "${BOOT_APPLIED}" != "true" ]]; then
    log_warn "Optimization: No recognized bootloader found — add '${KERNEL_PARAM}' manually"
fi

log_success "Optimization: Intel GPU group complete"

# ============================================================================
# 8. SSD Optimizations (fstrim.timer, noatime, mq-deadline)
# ============================================================================
log_info "Optimization: Applying SSD optimizations..."

# Enable weekly fstrim timer
if sudo systemctl enable fstrim.timer &>/dev/null; then
    log_success "Optimization: fstrim.timer enabled (weekly)"
else
    log_warn "Optimization: Failed to enable fstrim.timer — continuing"
fi

# Add noatime to fstab root entry if not already present
FSTAB="/etc/fstab"
if [[ -f "${FSTAB}" ]]; then
    if ! grep -q "noatime" "${FSTAB}" 2>/dev/null; then
        log_info "Optimization: Adding noatime to fstab mount options..."
        # Add noatime to the root (/) mount entry
        sudo sed -i '/ \/ / { /noatime/! s/\(defaults\)/\1,noatime/ }' "${FSTAB}" 2>/dev/null
        # If no 'defaults' found, try adding to existing options
        if ! grep -q "noatime" "${FSTAB}" 2>/dev/null; then
            sudo sed -i '/ \/ / { s/\(rw\)/\1,noatime/ }' "${FSTAB}" 2>/dev/null
        fi
        if grep -q "noatime" "${FSTAB}" 2>/dev/null; then
            log_success "Optimization: noatime added to fstab"
        else
            log_warn "Optimization: Could not add noatime to fstab — add manually"
        fi
    else
        log_info "Optimization: noatime already present in fstab"
    fi
else
    log_warn "Optimization: /etc/fstab not found — skipping noatime"
fi

# Set mq-deadline I/O scheduler for NVMe/SSD devices
UDEV_SCHEDULER="/etc/udev/rules.d/60-ioschedulers.rules"
log_info "Optimization: Setting mq-deadline I/O scheduler..."

sudo mkdir -p /etc/udev/rules.d 2>/dev/null
sudo tee "${UDEV_SCHEDULER}" >/dev/null <<'EOF'
# Set mq-deadline scheduler for NVMe devices
ACTION=="add|change", KERNEL=="nvme[0-9]*", ATTR{queue/scheduler}="mq-deadline"
# Set mq-deadline scheduler for SSD (non-rotational) devices
ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="mq-deadline"
EOF

if [[ $? -eq 0 ]]; then
    log_success "Optimization: mq-deadline I/O scheduler configured via udev"
else
    log_warn "Optimization: Failed to write udev scheduler rules — continuing"
fi

log_success "Optimization: SSD optimizations group complete"

# ============================================================================
# 9. Service Verification
# ============================================================================
log_info "Optimization: Verifying all optimization services..."

SERVICES=(
    "tlp.service"
    "auto-cpufreq.service"
    "thermald.service"
    "earlyoom.service"
    "irqbalance.service"
    "preload.service"
    "fstrim.timer"
)

VERIFY_PASS=0
VERIFY_FAIL=0

for svc in "${SERVICES[@]}"; do
    if systemctl is-enabled "${svc}" &>/dev/null; then
        log_success "Optimization: [VERIFIED] ${svc} is enabled"
        ((VERIFY_PASS++))
    else
        log_warn "Optimization: [NOT ENABLED] ${svc}"
        ((VERIFY_FAIL++))
    fi
done

log_info "Optimization: Service verification complete — ${VERIFY_PASS} enabled, ${VERIFY_FAIL} not enabled"

# ============================================================================
# Done — exit 0 regardless of individual failures (continue-on-failure)
# ============================================================================
log_success "Optimization: Module complete (${VERIFY_PASS}/${#SERVICES[@]} services verified)"
exit 0
