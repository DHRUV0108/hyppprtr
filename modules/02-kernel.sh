#!/bin/bash
#
# Hypr-Setup — Module 02: CachyOS Kernel Installation
#
# Installs the linux-cachyos kernel with BORE scheduler:
#   1. Detect bootloader (GRUB or systemd-boot)
#   2. Add CachyOS repositories to pacman.conf
#   3. Install linux-cachyos kernel
#   4. Install cachyos-settings (sysctl tuning)
#   5. Update bootloader configuration
#
# Bootloader handling:
#   - GRUB: detected via /boot/grub/grub.cfg
#   - systemd-boot: detected via /boot/loader/loader.conf
#   - Neither: log warning, skip kernel installation, exit 0
#
# On kernel install failure: preserve existing kernel, exit non-zero.
# Requirements: 2.6, 2.7, 2.8, 2.9, 2.10, 2.11
#

# --- 1. Detect bootloader ---
log_info "Kernel: Detecting bootloader..."

BOOTLOADER=""
if [[ -f /boot/grub/grub.cfg ]]; then
    BOOTLOADER="grub"
    log_info "Kernel: Detected GRUB bootloader"
elif [[ -f /boot/loader/loader.conf ]]; then
    BOOTLOADER="systemd-boot"
    log_info "Kernel: Detected systemd-boot bootloader"
else
    log_warn "Kernel: No supported bootloader detected (neither GRUB nor systemd-boot found)"
    log_warn "Kernel: Skipping kernel installation — unsupported bootloader"
    exit 0
fi

# --- 2. Add CachyOS repositories ---
log_info "Kernel: Adding CachyOS repositories..."

# Import CachyOS signing keys
if ! sudo pacman-key --recv-keys F3B607488DB35A47 --keyserver keyserver.ubuntu.com &>/dev/null; then
    log_warn "Kernel: Failed to receive CachyOS key from Ubuntu keyserver, trying alternative..."
    if ! sudo pacman-key --recv-keys F3B607488DB35A47 --keyserver keys.openpgp.org &>/dev/null; then
        log_error "Kernel: Failed to import CachyOS signing keys"
        exit 1
    fi
fi

if ! sudo pacman-key --lsign-key F3B607488DB35A47 &>/dev/null; then
    log_error "Kernel: Failed to locally sign CachyOS key"
    exit 1
fi

log_success "Kernel: CachyOS signing keys imported"

# Add CachyOS repositories to pacman.conf if not already present
PACMAN_CONF="/etc/pacman.conf"

if ! grep -q "\[cachyos\]" "${PACMAN_CONF}" 2>/dev/null; then
    log_info "Kernel: Adding CachyOS repository entries to ${PACMAN_CONF}..."

    # Add cachyos-v3 repo (for x86-64-v3 optimized packages)
    sudo tee -a "${PACMAN_CONF}" > /dev/null <<'EOF'

# CachyOS Repositories
[cachyos-v3]
Include = /etc/pacman.d/cachyos-v3-mirrorlist

[cachyos]
Include = /etc/pacman.d/cachyos-mirrorlist
EOF

    # Create mirrorlist files if not present
    if [[ ! -f /etc/pacman.d/cachyos-mirrorlist ]]; then
        sudo tee /etc/pacman.d/cachyos-mirrorlist > /dev/null <<'EOF'
Server = https://mirror.cachyos.org/repo/$repo/$arch
Server = https://de-1.cachyos.org/repo/$repo/$arch
Server = https://de-2.cachyos.org/repo/$repo/$arch
EOF
    fi

    if [[ ! -f /etc/pacman.d/cachyos-v3-mirrorlist ]]; then
        sudo tee /etc/pacman.d/cachyos-v3-mirrorlist > /dev/null <<'EOF'
Server = https://mirror.cachyos.org/repo/$repo/$arch
Server = https://de-1.cachyos.org/repo/$repo/$arch
Server = https://de-2.cachyos.org/repo/$repo/$arch
EOF
    fi

    log_success "Kernel: CachyOS repositories added to pacman.conf"
else
    log_info "Kernel: CachyOS repositories already present in pacman.conf"
fi

# Refresh package databases
log_info "Kernel: Refreshing package databases..."
if ! sudo pacman -Sy &>/dev/null; then
    log_error "Kernel: Failed to refresh package databases"
    exit 1
fi

log_success "Kernel: Package databases refreshed"

# --- 3. Install linux-cachyos kernel with BORE scheduler ---
log_info "Kernel: Installing linux-cachyos kernel (BORE scheduler)..."

if ! sudo pacman -S --noconfirm linux-cachyos linux-cachyos-headers &>/dev/null; then
    log_error "Kernel: Failed to install linux-cachyos kernel"
    log_error "Kernel: Preserving existing kernel configuration unchanged"
    exit 1
fi

log_success "Kernel: linux-cachyos kernel installed successfully"

# --- 4. Install cachyos-settings ---
log_info "Kernel: Installing cachyos-settings for sysctl tuning..."

if ! sudo pacman -S --noconfirm cachyos-settings &>/dev/null; then
    log_warn "Kernel: Failed to install cachyos-settings — continuing without sysctl tuning"
else
    log_success "Kernel: cachyos-settings installed"
fi

# --- 5. Update bootloader ---
log_info "Kernel: Updating bootloader (${BOOTLOADER})..."

case "${BOOTLOADER}" in
    grub)
        if ! sudo grub-mkconfig -o /boot/grub/grub.cfg &>/dev/null; then
            log_error "Kernel: Failed to regenerate GRUB configuration"
            exit 1
        fi
        log_success "Kernel: GRUB configuration updated with new kernel entry"
        ;;
    systemd-boot)
        if ! sudo bootctl update &>/dev/null; then
            log_warn "Kernel: bootctl update returned non-zero (may be non-critical)"
        fi

        # Reinstall kernel to regenerate boot entries via mkinitcpio hook
        if ! sudo reinstall-kernels &>/dev/null 2>&1; then
            # Fallback: manually create boot entry if reinstall-kernels isn't available
            log_info "Kernel: Creating systemd-boot entry manually..."

            entry_file="/boot/loader/entries/linux-cachyos.conf"
            root_partuuid="$(findmnt -n -o PARTUUID /)"

            if [[ -n "${root_partuuid}" ]]; then
                sudo tee "${entry_file}" > /dev/null <<EOF
title   CachyOS Linux (BORE)
linux   /vmlinuz-linux-cachyos
initrd  /initramfs-linux-cachyos.img
options root=PARTUUID=${root_partuuid} rw quiet splash
EOF
                log_success "Kernel: systemd-boot entry created"
            else
                log_warn "Kernel: Could not determine root PARTUUID — boot entry may need manual configuration"
            fi
        fi

        # Set default entry to CachyOS kernel
        if [[ -f /boot/loader/loader.conf ]]; then
            if ! grep -q "default.*linux-cachyos" /boot/loader/loader.conf 2>/dev/null; then
                sudo sed -i 's/^default.*/default linux-cachyos.conf/' /boot/loader/loader.conf 2>/dev/null \
                    || log_warn "Kernel: Could not set default boot entry — check /boot/loader/loader.conf"
            fi
        fi

        log_success "Kernel: systemd-boot configuration updated"
        ;;
esac

# --- Done ---
log_success "Kernel: CachyOS kernel installation complete (bootloader: ${BOOTLOADER})"
exit 0
