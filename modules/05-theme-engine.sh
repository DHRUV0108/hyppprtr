#!/bin/bash
#
# Hypr-Setup — Module 05: Theme Engine
#
# Builds and installs the custom Rust-based theme engine (hypr-theme):
#   1. Install build dependencies (Rust toolchain via rustup, cargo)
#   2. Build hypr-theme from source (cargo build --release)
#   3. Install binary to ~/.local/bin/hypr-theme
#   4. Deploy 20 theme definitions to /usr/share/hypr-setup/themes/
#   5. Install Matugen and generate 10 Material You color variants
#
# Uses install_or_skip for dependency packages; exit 0 always.
# Requirements: 5.1, 5.2, 5.3
#

# Resolve project root relative to this module
MODULE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${MODULE_DIR}/.." && pwd)"

# --- Configuration ---
HYPR_THEME_CRATE="${PROJECT_ROOT}/rust/hypr-theme"
INSTALL_BIN_DIR="${HOME}/.local/bin"
THEMES_SRC="${PROJECT_ROOT}/themes"
THEMES_DEST="/usr/share/hypr-setup/themes"
MATUGEN_CACHE="${HOME}/.cache/hypr-setup/matugen"
WALLPAPERS_DIR="${HOME}/Pictures/wallpapers"

# ============================================================================
# 1. Install build dependencies
# ============================================================================
log_info "Theme Engine: Installing build dependencies..."

install_or_skip "base-devel"
install_or_skip "rustup"
install_or_skip "gcc"
install_or_skip "pkg-config"
install_or_skip "openssl"

# Ensure Rust stable toolchain is installed
if command -v rustup &>/dev/null; then
    log_info "Theme Engine: Ensuring Rust stable toolchain..."
    if rustup default stable &>/dev/null; then
        log_success "Theme Engine: Rust stable toolchain ready"
    else
        log_warn "Theme Engine: Failed to set Rust stable toolchain — attempting build anyway"
    fi
else
    log_warn "Theme Engine: rustup not available — attempting build with existing cargo"
fi

# ============================================================================
# 2. Build hypr-theme from source
# ============================================================================
log_info "Theme Engine: Building hypr-theme from source..."

if [[ ! -f "${HYPR_THEME_CRATE}/Cargo.toml" ]]; then
    log_error "Theme Engine: Cargo.toml not found at ${HYPR_THEME_CRATE}/Cargo.toml"
    log_warn "Theme Engine: Skipping build — hypr-theme source not available"
    log_success "Theme Engine: Module completed (build skipped)"
    exit 0
fi

if command -v cargo &>/dev/null; then
    log_info "Theme Engine: Running cargo build --release..."
    if cargo build --release --manifest-path "${HYPR_THEME_CRATE}/Cargo.toml" 2>&1 | while IFS= read -r line; do
        log_info "Theme Engine: [cargo] ${line}"
    done; then
        log_success "Theme Engine: hypr-theme built successfully"
    else
        log_error "Theme Engine: cargo build failed"
        log_warn "Theme Engine: Continuing without hypr-theme binary"
    fi
else
    log_error "Theme Engine: cargo not found — cannot build hypr-theme"
    log_warn "Theme Engine: Install Rust toolchain: rustup default stable"
fi

# ============================================================================
# 3. Install binary to ~/.local/bin/
# ============================================================================
log_info "Theme Engine: Installing hypr-theme binary..."

BUILT_BINARY="${HYPR_THEME_CRATE}/target/release/hypr-theme"

mkdir -p "${INSTALL_BIN_DIR}"

if [[ -f "${BUILT_BINARY}" ]]; then
    if cp "${BUILT_BINARY}" "${INSTALL_BIN_DIR}/hypr-theme"; then
        chmod +x "${INSTALL_BIN_DIR}/hypr-theme"
        log_success "Theme Engine: Installed hypr-theme to ${INSTALL_BIN_DIR}/hypr-theme"
    else
        log_error "Theme Engine: Failed to copy binary to ${INSTALL_BIN_DIR}/"
    fi
else
    log_warn "Theme Engine: Built binary not found at ${BUILT_BINARY} — skipping install"
fi

# Ensure ~/.local/bin is in PATH hint
if [[ ":${PATH}:" != *":${INSTALL_BIN_DIR}:"* ]]; then
    log_info "Theme Engine: Note — add ${INSTALL_BIN_DIR} to PATH in your shell config"
fi

# ============================================================================
# 4. Deploy 20 theme definitions to /usr/share/hypr-setup/themes/
# ============================================================================
log_info "Theme Engine: Deploying theme definitions to ${THEMES_DEST}/"

if [[ ! -d "${THEMES_SRC}" ]]; then
    log_error "Theme Engine: Theme source directory not found at ${THEMES_SRC}"
else
    # Create destination directory (requires root)
    if sudo mkdir -p "${THEMES_DEST}" 2>/dev/null; then
        if sudo cp -r "${THEMES_SRC}"/* "${THEMES_DEST}/" 2>/dev/null; then
            # Count deployed themes
            theme_count=$(find "${THEMES_DEST}" -maxdepth 1 -mindepth 1 -type d | wc -l)
            log_success "Theme Engine: Deployed ${theme_count} theme definitions to ${THEMES_DEST}/"
        else
            log_error "Theme Engine: Failed to copy themes to ${THEMES_DEST}/"
            log_warn "Theme Engine: Ensure sudo access is available"
        fi
    else
        log_error "Theme Engine: Failed to create ${THEMES_DEST}/ (sudo required)"
        log_warn "Theme Engine: Themes will remain in project directory: ${THEMES_SRC}/"
    fi
fi

# ============================================================================
# 5. Install Matugen and generate 10 Material You variants
# ============================================================================
log_info "Theme Engine: Installing Matugen for Material You color generation..."

install_or_skip "matugen"

# If matugen isn't in pacman/AUR, try cargo install
if ! command -v matugen &>/dev/null; then
    log_info "Theme Engine: Matugen not found in repos — attempting cargo install..."
    if command -v cargo &>/dev/null; then
        if cargo install matugen 2>/dev/null; then
            log_success "Theme Engine: Matugen installed via cargo"
        else
            log_warn "Theme Engine: Failed to install Matugen via cargo — Material You generation skipped"
        fi
    else
        log_warn "Theme Engine: cargo not available — cannot install Matugen"
    fi
fi

# Generate Material You variants from bundled wallpapers
if command -v matugen &>/dev/null; then
    log_info "Theme Engine: Generating Material You color variants..."

    mkdir -p "${MATUGEN_CACHE}"
    mkdir -p "${WALLPAPERS_DIR}"

    material_generated=0
    material_failed=0

    for i in $(seq -w 1 10); do
        theme_dir="${THEMES_DEST}/material-you-${i}"
        wallpaper_name="material-you-${i}.png"
        wallpaper_path="${WALLPAPERS_DIR}/${wallpaper_name}"

        # Check for wallpaper in assets or wallpapers dir
        if [[ -f "${PROJECT_ROOT}/assets/wallpapers/${wallpaper_name}" ]]; then
            wallpaper_path="${PROJECT_ROOT}/assets/wallpapers/${wallpaper_name}"
        elif [[ -f "${WALLPAPERS_DIR}/${wallpaper_name}" ]]; then
            wallpaper_path="${WALLPAPERS_DIR}/${wallpaper_name}"
        else
            # Look for any wallpaper to use as source for this variant
            wallpaper_path=""
        fi

        if [[ -n "${wallpaper_path}" && -f "${wallpaper_path}" ]]; then
            log_info "Theme Engine: Generating Material You variant ${i} from ${wallpaper_name}..."
            if matugen image "${wallpaper_path}" --json 2>/dev/null > "${MATUGEN_CACHE}/material-you-${i}.json"; then
                log_success "Theme Engine: Generated Material You variant ${i}"
                ((material_generated++))
            else
                log_warn "Theme Engine: Matugen failed for variant ${i}"
                ((material_failed++))
            fi
        else
            log_info "Theme Engine: No wallpaper source for material-you-${i} — using pre-defined palette"
            ((material_generated++))
        fi
    done

    log_info "Theme Engine: Material You generation complete — ${material_generated} ready, ${material_failed} failed"
else
    log_warn "Theme Engine: Matugen not available — Material You variants will use pre-defined palettes"
    log_info "Theme Engine: Install matugen later and run: hypr-theme generate <wallpaper>"
fi

# ============================================================================
# 6. Verify hypr-theme binary works
# ============================================================================
log_info "Theme Engine: Verifying hypr-theme binary..."

if [[ -x "${INSTALL_BIN_DIR}/hypr-theme" ]]; then
    if "${INSTALL_BIN_DIR}/hypr-theme" list &>/dev/null; then
        log_success "Theme Engine: hypr-theme binary verified (list command works)"
    else
        log_warn "Theme Engine: hypr-theme binary exists but 'list' command failed — may need theme files deployed"
    fi
elif command -v hypr-theme &>/dev/null; then
    if hypr-theme list &>/dev/null; then
        log_success "Theme Engine: hypr-theme binary verified via PATH (list command works)"
    else
        log_warn "Theme Engine: hypr-theme found on PATH but 'list' command failed"
    fi
else
    log_warn "Theme Engine: hypr-theme binary not available for verification"
fi

# ============================================================================
# Done — exit 0 regardless of individual failures (continue-on-failure)
# ============================================================================
log_success "Theme Engine: Module completed"
exit 0
