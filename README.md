# Hypr-Setup

Modular Hyprland desktop environment installer for Arch Linux, targeting the HP EliteBook 840 G1. Provisions a complete AI-augmented development command center from a minimal Arch base install.

```
 ██╗  ██╗██╗   ██╗██████╗ ██████╗       ███████╗███████╗████████╗██╗   ██╗██████╗
 ██║  ██║╚██╗ ██╔╝██╔══██╗██╔══██╗      ██╔════╝██╔════╝╚══██╔══╝██║   ██║██╔══██╗
 ███████║ ╚████╔╝ ██████╔╝██████╔╝█████╗███████╗█████╗     ██║   ██║   ██║██████╔╝
 ██╔══██║  ╚██╔╝  ██╔═══╝ ██╔══██╗╚════╝╚════██║██╔══╝     ██║   ██║   ██║██╔═══╝
 ██║  ██║   ██║   ██║     ██║  ██║      ███████║███████╗   ██║   ╚██████╔╝██║
 ╚═╝  ╚═╝   ╚═╝   ╚═╝     ╚═╝  ╚═╝      ╚══════╝╚══════╝   ╚═╝    ╚═════╝ ╚═╝
```

## Features

- **CachyOS kernel** with BORE scheduler for desktop responsiveness
- **Hyprland compositor** with macOS-hybrid aesthetics
- **20-theme switching engine** (10 community + 10 Material You)
- **Developer tooling** — containers, language managers, cloud CLIs
- **Bare-metal AI inference** with sandboxed agent frameworks (Podman)
- **Multi-display hot-plug** support and touchscreen integration
- **Zero-trust security** — AppArmor, Firejail, rootless Podman, default-deny firewall
- **Ratatui TUI dashboard** — system metrics, AI agent status, security overview
- **Obsidian second-brain** semantic linking daemon

## Requirements

- Arch Linux (x86_64) base install
- HP EliteBook 840 G1 (Intel HD 4400, touchscreen) or similar hardware
- Internet connection
- At least 2 GB free disk space (more recommended)

## Quick Start

```bash
git clone https://github.com/your-user/hypr-setup.git
cd hypr-setup
chmod +x install.sh
./install.sh
```

## Usage

```bash
# Run full installation
./install.sh

# Skip specific modules
./install.sh --skip theme-engine,wallpaper

# Run only specific modules
./install.sh --only preflight,base-packages,hyprland-config

# Show help
./install.sh --help
```

Module names are derived from filenames in `modules/` by stripping the numeric prefix and `.sh` suffix (e.g., `01-preflight.sh` → `preflight`).

## Installation Modules

| # | Module | Description |
|---|--------|-------------|
| 01 | preflight | System checks, dependency validation |
| 02 | kernel | CachyOS kernel with BORE scheduler |
| 03 | base-packages | Core Wayland/Hyprland packages |
| 04 | hyprland-config | Compositor config (animations, keybinds, plugins) |
| 05 | theme-engine | 20-theme switching system |
| 06 | wallpaper | Wallpaper daemon and assets |
| 07 | shell | Zsh + Starship prompt |
| 08 | apps | Daily-driver applications |
| 09 | dev | Developer tooling and language managers |
| 10 | ai-harness | AI frameworks in rootless containers |
| 11 | dashboard | Ratatui TUI system monitor |
| 12 | notifications | SwayNC notification center |
| 13 | optimization | Performance tuning for Intel HD 4400 |
| 14 | touchscreen | Touchscreen gesture support |
| 15 | display | Multi-monitor with Kanshi |
| 16 | security | AppArmor, Firejail, firewalld hardening |
| 17 | docs | Generate documentation |
| 18 | kde-fallback | KDE Plasma fallback session |
| 19 | skills | Kiro AI skill files |
| 20 | verify | Post-install verification |

## Project Structure

```
hypr-setup/
├── install.sh              # Entry point
├── lib/                    # Shared Bash libraries
├── modules/                # Installer modules (numbered)
├── rust/                   # Custom Rust components
│   ├── hypr-theme/         # Theme switching CLI
│   ├── hypr-dash/          # Ratatui system monitor TUI
│   ├── hypr-mcp/           # MCP server for AI orchestration
│   └── hypr-semantic/      # Obsidian semantic linking daemon
├── config/                 # Dotfile templates
├── themes/                 # Theme definitions (TOML)
├── containers/             # Containerfiles for sandboxed AI tools
├── assets/                 # Static assets
├── scripts/                # Utility scripts
├── tests/                  # bats test files
└── docs/                   # Generated documentation
```

## Design Principles

- **Modular** — each subsystem is independent, can be skipped or run solo
- **Continue-on-failure** — individual package failures never abort a module
- **Idempotent** — re-running skips completed modules via state tracking
- **Strict language policy** — C/C++/Rust/Zig on host; Python/Node only in containers

## Tech Stack

| Component | Technology |
|-----------|------------|
| Shell scripts | Bash + bats-core tests |
| Custom tools | Rust (clap, ratatui, tokio, serde) |
| Containers | Rootless Podman / Docker |
| Language mgmt | mise |
| Testing | bats-core (Bash), proptest (Rust) |

## Building Rust Components

```bash
# Build all Rust crates
for crate in rust/hypr-theme rust/hypr-dash rust/hypr-mcp rust/hypr-semantic; do
  cargo build --release --manifest-path "$crate/Cargo.toml"
done

# Run tests for a specific crate
cargo test --manifest-path rust/hypr-theme/Cargo.toml
```

## Running Tests

```bash
# Bash tests
npm install   # installs bats
npx bats tests/

# Lint shell scripts
shellcheck install.sh lib/*.sh modules/*.sh scripts/*.sh
```

## License

MIT
