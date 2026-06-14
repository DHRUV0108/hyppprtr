#!/bin/bash
#
# Hypr-Setup — Module 17: Documentation Generation
#
# Generates comprehensive markdown documentation into the docs/ directory:
#   1. docs/README.md — Project overview and quickstart
#   2. docs/ARCHITECTURE.md — System architecture with Mermaid diagrams
#   3. docs/KEYBINDINGS.md — Categorized keyboard shortcut reference
#   4. docs/THEMES.md — Theme gallery (palette, source, backend)
#   5. docs/AI-TOOLS.md — AI tools reference and usage
#   6. docs/TROUBLESHOOTING.md — ≥10 problem/solution entries
#
# On any generation failure, logs warning and continues.
# Always exits 0 (continue-on-failure).
#
# Requirements: 17.1, 17.2, 17.3, 17.4, 17.5, 17.6
#

# Resolve project root relative to this module
MODULE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${MODULE_DIR}/.." && pwd)"

# --- Configuration ---
DOCS_DIR="${PROJECT_ROOT}/docs"

# --- Ensure docs directory exists ---
mkdir -p "${DOCS_DIR}"

log_info "Docs: Generating documentation into ${DOCS_DIR}/"

# --- Helper: write a file safely, log and continue on failure ---
generate_doc() {
    local filepath="$1"
    local description="$2"
    local content="$3"

    log_info "Docs: Generating ${description}..."

    if printf '%s' "${content}" > "${filepath}"; then
        log_success "Docs: Generated ${description}"
        return 0
    else
        log_warn "Docs: Failed to generate ${description} — continuing"
        return 1
    fi
}

# ============================================================================
# 1. docs/README.md
# ============================================================================
read -r -d '' README_CONTENT << 'HEREDOC'
# Hypr-Setup

A bare-metal Hyprland desktop environment installer for Arch Linux, targeting the HP EliteBook 840 G1.

## Overview

Hypr-Setup provisions a complete AI-augmented development command center from a minimal Arch base install. It covers everything from kernel optimization to AI inference harnesses, with a focus on visual polish and developer productivity.

## Key Features

- **CachyOS Kernel** — BORE scheduler for responsive desktop performance
- **Hyprland Compositor** — macOS-hybrid aesthetics with spring-based animations
- **20-Theme Engine** — Switch between 10 community + 10 Material You themes in under 3 seconds
- **Developer Tooling** — Containers, language managers, cloud CLIs
- **AI Harness** — Bare-metal inference with sandboxed agent frameworks
- **Multi-Display** — Hot-plug support with per-monitor workspaces
- **Touchscreen** — Multi-touch gestures and on-screen keyboard
- **Zero-Trust Security** — AppArmor, Firejail, rootless Podman, default-deny firewall
- **System Monitor** — Ratatui TUI with real-time thermals, security events, AI agent status
- **KDE Fallback** — Plasma 6 session available from SDDM if Hyprland has issues

## Quick Start

```bash
# Clone the repository
git clone https://github.com/your-user/hypr-setup.git
cd hypr-setup

# Run the full installer
./install.sh

# Run specific modules only
./install.sh --only preflight,kernel,base-packages

# Skip specific modules
./install.sh --skip touchscreen,kde-fallback
```

## Requirements

- Arch Linux (x86_64) with base install
- Active network connection
- At least 50GB free disk space
- Bash 5.0 or later

## Installer Modules

| # | Module | Description |
|---|--------|-------------|
| 01 | preflight | System validation and backup |
| 02 | kernel | CachyOS kernel with BORE scheduler |
| 03 | base-packages | Hyprland, Wayland, SDDM, PipeWire |
| 04 | hyprland-config | Compositor config, plugins, keybindings |
| 05 | theme-engine | Build and install hypr-theme (Rust CLI) |
| 06 | wallpaper | swww, mpvpaper, Hyprwinwrap, rofi picker |
| 07 | shell | Terminals, Zsh, CLI tools, aliases |
| 08 | apps | Browsers, editors, media, productivity |
| 09 | dev | mise, Docker, Podman, K8s, cloud CLIs |
| 10 | ai-harness | AI tools, MCP server, containers |
| 11 | dashboard | Ratatui TUI + Obsidian vault |
| 12 | notifications | SwayNC notification center |
| 13 | optimization | TLP, auto-cpufreq, zram, earlyoom |
| 14 | touchscreen | Hyprgrass, wvkbd, camera |
| 15 | display | kanshi, multi-monitor, nwg-displays |
| 16 | security | AppArmor, Firejail, firewalld |
| 17 | docs | Documentation generation |
| 18 | kde-fallback | KDE Plasma 6 + theme sync |
| 19 | skills | AI skills + Obsidian bookmarks |
| 20 | verify | Post-install verification |

## Design Principles

- **Modular**: Each subsystem is an independent module that can be skipped or run solo
- **Continue-on-failure**: Individual package failures never abort a module
- **Idempotent**: Re-running skips already-completed modules via state tracking
- **Language Policy**: C/C++/Rust/Zig on host; Python/Node only in containers

## Documentation

- [Architecture](ARCHITECTURE.md) — System design with Mermaid diagrams
- [Keybindings](KEYBINDINGS.md) — Keyboard shortcut reference
- [Themes](THEMES.md) — Theme gallery with palettes
- [AI Tools](AI-TOOLS.md) — AI tool reference
- [Troubleshooting](TROUBLESHOOTING.md) — Common problems and solutions

## License

MIT
HEREDOC

generate_doc "${DOCS_DIR}/README.md" "README.md" "${README_CONTENT}"

# ============================================================================
# 2. docs/ARCHITECTURE.md
# ============================================================================
read -r -d '' ARCHITECTURE_CONTENT << 'HEREDOC'
# Architecture

## High-Level System Overview

Hypr-Setup is structured as a pipeline of independent, idempotent Bash modules orchestrated by a master installer script. Each module handles a discrete responsibility and communicates status through a shared state file.

### Core Architecture Principles

1. **Language Policy**: Only C/C++/Rust/Zig binaries run on the host. Python/Node tools are containerized via rootless Podman.
2. **Zero-Trust Security**: All untrusted processes (browsers, AI agents) run under AppArmor + Firejail. Network defaults to deny-all via firewalld.
3. **Idempotency**: Every module checks state before acting, making re-runs safe after partial failures.

## Module Dependency Graph

```mermaid
graph TB
    subgraph "Master Installer"
        CLI[CLI Parser] --> Orchestrator[Module Orchestrator]
        Orchestrator --> StateManager[State Manager]
        Orchestrator --> Logger[Logger]
    end

    subgraph "Installation Modules"
        M01[01-preflight] --> M02[02-kernel]
        M02 --> M03[03-base-packages]
        M03 --> M04[04-hyprland-config]
        M04 --> M05[05-theme-engine]
        M05 --> M06[06-wallpaper]
        M06 --> M07[07-shell]
        M07 --> M08[08-apps]
        M08 --> M09[09-dev]
        M09 --> M10[10-ai-harness]
        M10 --> M11[11-dashboard]
        M11 --> M12[12-notifications]
        M12 --> M13[13-optimization]
        M13 --> M14[14-touchscreen]
        M14 --> M15[15-display]
        M15 --> M16[16-security]
        M16 --> M17[17-docs]
        M17 --> M18[18-kde-fallback]
        M18 --> M19[19-skills]
        M19 --> M20[20-verify]
    end

    subgraph "Custom Rust Components"
        TE[hypr-theme<br/>Theme Engine CLI]
        TUI[hypr-dash<br/>Ratatui TUI]
        MCP[hypr-mcp<br/>MCP Server]
        SD[hypr-semantic<br/>Semantic Daemon]
    end

    subgraph "Security Layer"
        AA[AppArmor Profiles]
        FJ[Firejail Profiles]
        FW[firewalld Rules]
        PM[Rootless Podman]
    end

    M05 -.->|builds| TE
    M11 -.->|builds| TUI
    M10 -.->|builds| MCP
    M11 -.->|builds| SD
    M16 -.->|deploys| AA
    M16 -.->|deploys| FJ
    M16 -.->|deploys| FW
```

## Module Execution Flow

```mermaid
sequenceDiagram
    participant User
    participant Installer as install.sh
    participant State as state.json
    participant Module as Module N
    participant Log as install.log

    User->>Installer: ./install.sh [flags]
    Installer->>Installer: Parse CLI flags
    Installer->>State: Load previous state
    Installer->>User: Display banner + plan

    loop For each module
        Installer->>State: Check module status
        alt Already completed
            Installer->>Log: Skip (idempotent)
        else Not completed
            Installer->>Module: Execute module
            Module->>Log: Write output
            alt Success
                Module-->>Installer: exit 0
                Installer->>State: Mark completed
            else Failure
                Module-->>Installer: exit non-zero
                Installer->>State: Mark failed
                Installer->>Log: Log error
            end
        end
    end

    Installer->>User: Summary report
```

## Theme Engine Architecture

```mermaid
graph TD
    CLI[CLI: hypr-theme apply name] --> Resolver[Theme Resolver]
    Resolver -->|valid| Applicator[Theme Applicator]
    Resolver -->|invalid| ErrExit[Exit 1 + list themes]

    Applicator --> Hypr[Hyprland Colors]
    Applicator --> WB[Waybar CSS]
    Applicator --> Term[Terminals<br/>Ghostty/Warp/Kitty]
    Applicator --> GTK[GTK + Icons + Cursor]
    Applicator --> Wall[Wallpaper via swww]
    Applicator --> Sound[Notification Sounds]
    Applicator --> Star[Starship Palette]
    Applicator --> KDE[KDE Plasma Sync]
    Applicator --> Persist[Persist to theme.toml]
```

## Language Policy Enforcement

```mermaid
graph LR
    subgraph "Host - Bare Metal"
        Bash[Bash Scripts]
        Rust[Rust Binaries]
        C[C/C++ Tools]
    end

    subgraph "Containers - Rootless Podman"
        Python[Python Runtimes<br/>CrewAI, LangGraph, Aider]
        Node[Node.js Runtimes]
        Agents[AI Agent Frameworks<br/>OpenHands]
    end
```

## Security Architecture

```mermaid
graph TB
    subgraph "Enforcement Layers"
        Kernel[Kernel: AppArmor LSM]
        Sandbox[Sandbox: Firejail]
        Container[Container: Podman rootless]
        Network[Network: firewalld]
    end

    subgraph "Protected Processes"
        Browsers[Browsers<br/>Zen, Thorium]
        AIHost[AI on Host<br/>Kiro, Claude Code]
        AIContainer[AI in Container<br/>Aider, CrewAI]
    end

    Browsers --> Sandbox
    Browsers --> Kernel
    AIHost --> Sandbox
    AIHost --> Kernel
    AIContainer --> Container
    AIContainer --> Network
    Network -->|default-deny| Firewall[Allow: DNS, HTTP, HTTPS, SSH only]
```

## Data Flow

| Component | State Location | Format |
|-----------|---------------|--------|
| Installer state | `~/.local/share/hypr-setup/state.json` | JSON |
| Active theme | `~/.config/hypr-setup/theme.toml` | TOML |
| Install log | `~/.local/share/hypr-setup/install.log` | Plaintext |
| Theme definitions | `themes/<name>/theme.toml` | TOML |
| Container manifest | `~/.local/share/hypr-setup/containerized-tools.json` | JSON |
| Verification report | `~/.local/share/hypr-setup/verification-report.json` | JSON |

## Directory Layout

```
hypr-setup/
├── install.sh          # Entry point
├── lib/                # Shared Bash libraries
├── modules/            # Numbered installer modules (01-20)
├── rust/               # Custom Rust components (4 crates)
├── config/             # Dotfile templates
├── themes/             # 20 theme definitions (TOML)
├── assets/             # Static assets (banner, wallpapers, sounds)
├── containers/         # Containerfiles for sandboxed tools
├── scripts/            # Standalone utility scripts
├── docs/               # Generated documentation (this directory)
├── skills/             # AI skill markdown files
└── tests/              # bats test files
```
HEREDOC

generate_doc "${DOCS_DIR}/ARCHITECTURE.md" "ARCHITECTURE.md" "${ARCHITECTURE_CONTENT}"

# ============================================================================
# 3. docs/KEYBINDINGS.md
# ============================================================================
read -r -d '' KEYBINDINGS_CONTENT << 'HEREDOC'
# Keybindings

All keybindings use **SUPER** (Windows/Meta key) as the primary modifier.

## Workspace Navigation

| Keybinding | Action |
|-----------|--------|
| `SUPER + 1-0` | Switch to workspace 1-10 |
| `SUPER + SHIFT + 1-0` | Move active window to workspace 1-10 |
| `SUPER + Mouse Scroll` | Cycle through workspaces |
| `SUPER + TAB` | Workspace overview (Hyprexpo) |

## Window Management

| Keybinding | Action |
|-----------|--------|
| `SUPER + Left` | Tile window left |
| `SUPER + Right` | Tile window right |
| `SUPER + Up` | Tile window up |
| `SUPER + Down` | Tile window down |
| `SUPER + F` | Toggle fullscreen |
| `SUPER + SHIFT + F` | Toggle floating |
| `SUPER + Q` | Close active window |
| `SUPER + Mouse Drag` | Move floating window |
| `SUPER + CTRL + Left/Right` | Resize window horizontally |
| `SUPER + CTRL + Up/Down` | Resize window vertically |

## Application Launchers

| Keybinding | Action |
|-----------|--------|
| `SUPER + Return` | Launch Ghostty (primary terminal) |
| `SUPER + SHIFT + Return` | Launch Warp (secondary terminal) |
| `SUPER + D` | Application launcher (rofi) |
| `SUPER + E` | File manager (Thunar) |
| `SUPER + B` | Browser (Zen Browser) |
| `SUPER + N` | Notification center toggle |
| `SUPER + O` | Obsidian vault |

## Screenshot & Screen Recording

| Keybinding | Action |
|-----------|--------|
| `SUPER + SHIFT + S` | Screenshot region (hyprshot) |
| `SUPER + SHIFT + P` | Screenshot active window |
| `SUPER + SHIFT + A` | Screenshot all monitors |
| `Print Screen` | Screenshot full screen |

## Plugin Toggles

| Keybinding | Action |
|-----------|--------|
| `SUPER + G` | Toggle Hyprglass (magnifier) |
| `SUPER + T` | Toggle Hyprtrails (window trails) |
| `SUPER + SHIFT + TAB` | Toggle Hyprspace (overview) |
| `SUPER + SHIFT + E` | Toggle Hyprexpo (workspace grid) |
| `SUPER + SHIFT + B` | Toggle Hyprbars (title bars) |
| `SUPER + SHIFT + C` | Toggle hypr-dynamic-cursors |
| `SUPER + SHIFT + G` | Toggle Hyprfocus (dim inactive) |

## Wallpaper

| Keybinding | Action |
|-----------|--------|
| `SUPER + W` | Open wallpaper picker (rofi) |
| `SUPER + SHIFT + W` | Random wallpaper |

## System Controls (via Waybar / Control Center)

| Keybinding | Action |
|-----------|--------|
| `SUPER + L` | Lock screen |
| `SUPER + SHIFT + Q` | Logout menu |
| `SUPER + CTRL + L` | Suspend |
| `XF86AudioRaiseVolume` | Volume up |
| `XF86AudioLowerVolume` | Volume down |
| `XF86AudioMute` | Toggle mute |
| `XF86MonBrightnessUp` | Brightness up |
| `XF86MonBrightnessDown` | Brightness down |

## Touchscreen Gestures

| Gesture | Action |
|---------|--------|
| 3-finger swipe left/right | Switch workspace |
| Pinch-to-zoom | Zoom in/out (supported apps) |
| 4-finger swipe down | Open notification center |
HEREDOC

generate_doc "${DOCS_DIR}/KEYBINDINGS.md" "KEYBINDINGS.md" "${KEYBINDINGS_CONTENT}"

# ============================================================================
# 4. docs/THEMES.md
# ============================================================================
read -r -d '' THEMES_CONTENT << 'HEREDOC'
# Theme Gallery

Hypr-Setup includes 20 switchable themes: 10 community themes and 10 Material You variants. Switch themes instantly with:

```bash
hypr-theme apply <theme-name>
hypr-theme list
hypr-theme current
```

## Community Themes

### Catppuccin (Mocha)

| Property | Value |
|----------|-------|
| **Source** | Community |
| **Palette** | Background: `#1e1e2e` · Foreground: `#cdd6f4` · Accent: `#89b4fa` |
| **GTK Theme** | Catppuccin-Mocha-Standard-Blue-Dark |
| **Icons** | Papirus-Dark |
| **Wallpaper Backend** | swww |

### Nord

| Property | Value |
|----------|-------|
| **Source** | Community |
| **Palette** | Background: `#2e3440` · Foreground: `#eceff4` · Accent: `#88c0d0` |
| **GTK Theme** | Nordic-darker |
| **Icons** | Nordzy-dark |
| **Wallpaper Backend** | swww |

### Dracula

| Property | Value |
|----------|-------|
| **Source** | Community |
| **Palette** | Background: `#282a36` · Foreground: `#f8f8f2` · Accent: `#bd93f9` |
| **GTK Theme** | Dracula |
| **Icons** | Dracula |
| **Wallpaper Backend** | swww |

### Gruvbox

| Property | Value |
|----------|-------|
| **Source** | Community |
| **Palette** | Background: `#282828` · Foreground: `#ebdbb2` · Accent: `#fabd2f` |
| **GTK Theme** | Gruvbox-Dark |
| **Icons** | Gruvbox-Plus-Dark |
| **Wallpaper Backend** | swww |

### Tokyo Night

| Property | Value |
|----------|-------|
| **Source** | Community |
| **Palette** | Background: `#1a1b26` · Foreground: `#c0caf5` · Accent: `#7aa2f7` |
| **GTK Theme** | Tokyonight-Dark |
| **Icons** | Papirus-Dark |
| **Wallpaper Backend** | swww |

### Rosé Pine

| Property | Value |
|----------|-------|
| **Source** | Community |
| **Palette** | Background: `#191724` · Foreground: `#e0def4` · Accent: `#c4a7e7` |
| **GTK Theme** | RosePine-Main-BL |
| **Icons** | Rose-Pine |
| **Wallpaper Backend** | swww |

### Everforest

| Property | Value |
|----------|-------|
| **Source** | Community |
| **Palette** | Background: `#2d353b` · Foreground: `#d3c6aa` · Accent: `#a7c080` |
| **GTK Theme** | Everforest-Dark |
| **Icons** | Everforest-Dark |
| **Wallpaper Backend** | swww |

### Kanagawa

| Property | Value |
|----------|-------|
| **Source** | Community |
| **Palette** | Background: `#1f1f28` · Foreground: `#dcd7ba` · Accent: `#7e9cd8` |
| **GTK Theme** | Kanagawa |
| **Icons** | Papirus-Dark |
| **Wallpaper Backend** | swww |

### WhiteSur

| Property | Value |
|----------|-------|
| **Source** | Community |
| **Palette** | Background: `#2c2c2c` · Foreground: `#f2f2f2` · Accent: `#0a84ff` |
| **GTK Theme** | WhiteSur-Dark |
| **Icons** | WhiteSur-dark |
| **Wallpaper Backend** | swww |

### Colloid

| Property | Value |
|----------|-------|
| **Source** | Community |
| **Palette** | Background: `#242424` · Foreground: `#e0e0e0` · Accent: `#78aeed` |
| **GTK Theme** | Colloid-Dark |
| **Icons** | Colloid-dark |
| **Wallpaper Backend** | swww |

---

## Material You Themes

Material You themes are generated by Matugen from bundled wallpapers. Each derives its palette from the dominant colors of its associated wallpaper.

Regenerate from a custom wallpaper:
```bash
hypr-theme generate /path/to/wallpaper.png
```

### Material You 01

| Property | Value |
|----------|-------|
| **Source** | Material You (Matugen) |
| **Palette** | Auto-generated from bundled wallpaper |
| **GTK Theme** | adw-gtk3-dark (Material You colors) |
| **Icons** | Papirus-Dark (folder color matched) |
| **Wallpaper Backend** | swww |

### Material You 02

| Property | Value |
|----------|-------|
| **Source** | Material You (Matugen) |
| **Palette** | Auto-generated from bundled wallpaper |
| **GTK Theme** | adw-gtk3-dark (Material You colors) |
| **Icons** | Papirus-Dark (folder color matched) |
| **Wallpaper Backend** | swww |

### Material You 03

| Property | Value |
|----------|-------|
| **Source** | Material You (Matugen) |
| **Palette** | Auto-generated from bundled wallpaper |
| **GTK Theme** | adw-gtk3-dark (Material You colors) |
| **Icons** | Papirus-Dark (folder color matched) |
| **Wallpaper Backend** | swww |

### Material You 04

| Property | Value |
|----------|-------|
| **Source** | Material You (Matugen) |
| **Palette** | Auto-generated from bundled wallpaper |
| **GTK Theme** | adw-gtk3-dark (Material You colors) |
| **Icons** | Papirus-Dark (folder color matched) |
| **Wallpaper Backend** | mpvpaper |

### Material You 05

| Property | Value |
|----------|-------|
| **Source** | Material You (Matugen) |
| **Palette** | Auto-generated from bundled wallpaper |
| **GTK Theme** | adw-gtk3-dark (Material You colors) |
| **Icons** | Papirus-Dark (folder color matched) |
| **Wallpaper Backend** | swww |

### Material You 06

| Property | Value |
|----------|-------|
| **Source** | Material You (Matugen) |
| **Palette** | Auto-generated from bundled wallpaper |
| **GTK Theme** | adw-gtk3-dark (Material You colors) |
| **Icons** | Papirus-Dark (folder color matched) |
| **Wallpaper Backend** | swww |

### Material You 07

| Property | Value |
|----------|-------|
| **Source** | Material You (Matugen) |
| **Palette** | Auto-generated from bundled wallpaper |
| **GTK Theme** | adw-gtk3-dark (Material You colors) |
| **Icons** | Papirus-Dark (folder color matched) |
| **Wallpaper Backend** | Hyprwinwrap |

### Material You 08

| Property | Value |
|----------|-------|
| **Source** | Material You (Matugen) |
| **Palette** | Auto-generated from bundled wallpaper |
| **GTK Theme** | adw-gtk3-dark (Material You colors) |
| **Icons** | Papirus-Dark (folder color matched) |
| **Wallpaper Backend** | swww |

### Material You 09

| Property | Value |
|----------|-------|
| **Source** | Material You (Matugen) |
| **Palette** | Auto-generated from bundled wallpaper |
| **GTK Theme** | adw-gtk3-dark (Material You colors) |
| **Icons** | Papirus-Dark (folder color matched) |
| **Wallpaper Backend** | swww |

### Material You 10

| Property | Value |
|----------|-------|
| **Source** | Material You (Matugen) |
| **Palette** | Auto-generated from bundled wallpaper |
| **GTK Theme** | adw-gtk3-dark (Material You colors) |
| **Icons** | Papirus-Dark (folder color matched) |
| **Wallpaper Backend** | mpvpaper |

---

## Theme Components

Each theme applies to:

| Target | What Changes |
|--------|-------------|
| Hyprland | Border colors, shadow color |
| Waybar | Background, text, accent colors |
| Ghostty | Color scheme |
| Warp | Theme file |
| Kitty | Color scheme |
| GTK | Theme, icons, cursors |
| KDE Plasma | Color scheme sync |
| Starship | Prompt palette |
| SwayNC | Notification styling |
| Wallpaper | Matched wallpaper |
| Sounds | Notification sound |
HEREDOC

generate_doc "${DOCS_DIR}/THEMES.md" "THEMES.md" "${THEMES_CONTENT}"

# ============================================================================
# 5. docs/AI-TOOLS.md
# ============================================================================
read -r -d '' AI_TOOLS_CONTENT << 'HEREDOC'
# AI Tools

Hypr-Setup provisions a comprehensive AI development harness with bare-metal inference and sandboxed agent frameworks.

## Architecture

All AI tools follow the language policy:
- **On Host**: Only compiled tools (Rust, C) run directly
- **In Containers**: Python/Node-based frameworks run in rootless Podman containers
- **Security**: AppArmor + Firejail isolation for host tools; network-restricted containers for agents

## Host-Installed Tools

### Ollama
- **Type**: Local LLM inference server
- **Runtime**: Go binary (host)
- **Usage**: `ollama run <model>`, `ollama serve`
- **Models**: Pull any GGUF model (llama3, codellama, mistral, etc.)

### llm.c / llama2.c
- **Type**: Minimal C inference engines
- **Runtime**: Compiled C (host)
- **Usage**: Direct token generation, compiled for Intel HD 4400
- **Purpose**: Lightweight inference without Ollama overhead

### Kiro CLI
- **Type**: AI coding assistant
- **Runtime**: Host binary
- **Security**: AppArmor + Firejail confined
- **Usage**: IDE integration, command-line AI assistance

### Claude Code
- **Type**: AI coding assistant
- **Runtime**: Host binary
- **Security**: AppArmor + Firejail confined
- **Usage**: `claude` CLI for code generation and analysis

### hypr-mcp (Custom)
- **Type**: MCP (Model Context Protocol) server
- **Runtime**: Rust binary (built from source)
- **Purpose**: Orchestrates AI tool invocations for coding assistants
- **Interface**: Unix socket, JSON-RPC over stdio

### hypr-semantic (Custom)
- **Type**: Semantic linking daemon
- **Runtime**: Rust binary (built from source)
- **Purpose**: Connects Obsidian vault to local LLM for automatic bidirectional note linking
- **Interface**: Systemd user service, watches `~/second-brain/`

## Containerized Tools

### Aider
- **Type**: AI pair programming
- **Runtime**: Python (Podman container)
- **Network**: Localhost-only
- **Mounts**: Project directories (read-write)
- **API Keys**: Via pass store (read-only bind mount)

### CrewAI
- **Type**: Multi-agent orchestration framework
- **Runtime**: Python (Podman container)
- **Network**: Localhost-only
- **Mounts**: Workspace directories (read-write)
- **API Keys**: Via pass store (read-only bind mount)

### LangGraph
- **Type**: Stateful agent graph framework
- **Runtime**: Python (Podman container)
- **Network**: Localhost-only
- **Mounts**: Workspace directories (read-write)
- **API Keys**: Via pass store (read-only bind mount)

### OpenHands
- **Type**: Autonomous coding agent
- **Runtime**: Python (Podman container)
- **Network**: Localhost-only
- **Mounts**: Workspace directories (read-write)
- **API Keys**: Via pass store (read-only bind mount)

## API Key Management

Keys are stored in a GPG-encrypted pass store:

```bash
# Initialize (done during install)
pass init <gpg-id>

# Store a key
pass insert ai/openai-key

# Retrieve (used by containers via bind mount)
pass show ai/openai-key
```

Containers access keys through a read-only bind mount of the encrypted store, decrypting with the user's GPG key.

## Running Containerized Tools

```bash
# Aider
podman run --rm -it \
  --network=slirp4netns:allow_host_loopback=true \
  -v ~/projects:/workspace:rw \
  -v ~/.password-store:/pass-store:ro \
  hypr-setup/aider:latest

# CrewAI
podman run --rm -it \
  --network=slirp4netns:allow_host_loopback=true \
  -v ~/projects:/workspace:rw \
  hypr-setup/crewai:latest
```

## Monitoring

The Ratatui TUI (`hypr-dash`) displays:
- AI agent container status (running/stopped)
- LLM inference speed (tokens/second)
- Container resource usage

Launch with: `hypr-dash`
HEREDOC

generate_doc "${DOCS_DIR}/AI-TOOLS.md" "AI-TOOLS.md" "${AI_TOOLS_CONTENT}"

# ============================================================================
# 6. docs/TROUBLESHOOTING.md
# ============================================================================
read -r -d '' TROUBLESHOOTING_CONTENT << 'HEREDOC'
# Troubleshooting

Common problems and solutions for the Hypr-Setup environment.

---

## 1. Hyprland Fails to Launch

**Symptoms**: Black screen after login, SDDM returns to login prompt, or tty shows Hyprland crash.

**Solutions**:
- Check Hyprland logs: `cat ~/.local/share/hyprland/hyprland.log`
- Verify GPU driver is loaded: `lsmod | grep i915`
- Test with minimal config: `Hyprland -c /dev/null`
- Ensure Intel i915 GuC/HuC firmware is loaded: `dmesg | grep -i guc`
- Fall back to KDE session from SDDM if needed

---

## 2. Theme Switching Errors

**Symptoms**: `hypr-theme apply` fails, partial theme applied, or colors mismatched.

**Solutions**:
- Check theme engine log: `cat ~/.local/share/hypr-setup/theme-engine.log`
- Verify theme exists: `hypr-theme list`
- Check for missing assets: theme will fall back to Catppuccin with a warning
- Rebuild theme engine: `cargo build --release --manifest-path rust/hypr-theme/Cargo.toml`
- Reset to default: `hypr-theme apply catppuccin`

---

## 3. Display Hot-Plug Not Working

**Symptoms**: External monitor not detected, workspaces not migrated, Waybar missing on new display.

**Solutions**:
- Check kanshi status: `systemctl --user status kanshi`
- Restart kanshi: `systemctl --user restart kanshi`
- View connected displays: `hyprctl monitors`
- Check kanshi config: `cat ~/.config/kanshi/config`
- If monitor serial unrecognized, it uses the fallback profile (mirror mode)
- Run nwg-displays for manual arrangement

---

## 4. Audio Not Working (PipeWire)

**Symptoms**: No sound output, applications can't find audio device, volume controls unresponsive.

**Solutions**:
- Check PipeWire status: `systemctl --user status pipewire pipewire-pulse wireplumber`
- Restart audio stack: `systemctl --user restart pipewire wireplumber`
- List audio devices: `wpctl status`
- Set default sink: `wpctl set-default <sink-id>`
- Check if pulseaudio is conflicting: `pactl info` (should show PipeWire)
- Verify ALSA cards: `aplay -l`

---

## 5. Container Networking Issues

**Symptoms**: Podman containers can't reach network, DNS resolution fails inside container, AI tools timeout.

**Solutions**:
- Verify rootless Podman: `podman info | grep rootless`
- Check slirp4netns: `podman run --rm alpine ping -c1 1.1.1.1`
- Reset Podman network: `podman system reset` (destructive — removes containers)
- Check firewalld isn't blocking: `firewall-cmd --list-all`
- AI containers are localhost-only by design — they access APIs via host loopback
- Verify DNS inside container: `podman run --rm alpine nslookup archlinux.org`

---

## 6. AI Tool Failures

**Symptoms**: Ollama not responding, container-based tools crash, MCP server unreachable.

**Solutions**:
- Check Ollama: `systemctl --user status ollama` or `ollama list`
- Restart Ollama: `systemctl --user restart ollama`
- Check MCP server: verify Unix socket exists
- Container logs: `podman logs <container-name>`
- Verify pass store: `pass show ai/openai-key` (checks GPG decryption)
- Rebuild MCP server: `cargo build --release --manifest-path rust/hypr-mcp/Cargo.toml`

---

## 7. Touchscreen Not Detected

**Symptoms**: Touch input not registered, on-screen keyboard doesn't appear, gestures not working.

**Solutions**:
- Check input devices: `hyprctl devices`
- Verify Hyprgrass plugin loaded: `hyprctl plugins list | grep hyprgrass`
- Check touch device exists: `ls /dev/input/event* | xargs -I{} udevadm info -q all -n {}`
- Reload Hyprgrass: add to hyprland.conf `plugin = hyprgrass`
- wvkbd status: check if running `pgrep wvkbd`
- If no touchscreen hardware, these features are correctly skipped

---

## 8. Kernel Boot Issues (CachyOS)

**Symptoms**: System won't boot after kernel install, falls back to previous kernel, GRUB error.

**Solutions**:
- Boot previous kernel from GRUB/systemd-boot menu
- Check installed kernels: `ls /boot/vmlinuz-*`
- Regenerate initramfs: `sudo mkinitcpio -P`
- Update GRUB: `sudo grub-mkconfig -o /boot/grub/grub.cfg`
- Update systemd-boot: `sudo bootctl update`
- Verify CachyOS repos: `pacman -Sl cachyos`
- Check bootloader entries: `bootctl list` or `cat /boot/grub/grub.cfg`

---

## 9. Service Activation Failures

**Symptoms**: Services not starting at boot, systemd units in failed state, features missing after reboot.

**Solutions**:
- List failed services: `systemctl --failed` and `systemctl --user --failed`
- Check specific service: `systemctl status <service>` / `journalctl -u <service>`
- Common services to verify:
  - `sddm.service` (display manager)
  - `tlp.service` (power management)
  - `thermald.service` (thermal management)
  - `earlyoom.service` (OOM protection)
  - `fstrim.timer` (SSD maintenance)
  - `docker.service` (user-level, rootless)
- Re-enable: `sudo systemctl enable --now <service>`
- Check dependencies: `systemctl list-dependencies <service>`

---

## 10. Permission Errors (AppArmor / Firejail)

**Symptoms**: Application denied access to files, "Permission denied" in sandboxed apps, browser can't save downloads.

**Solutions**:
- Check AppArmor denials: `sudo dmesg | grep -i apparmor`
- View AppArmor status: `sudo aa-status`
- Temporarily disable profile: `sudo aa-complain /path/to/profile`
- Check Firejail profile: `firejail --debug <app>`
- Browser download path must be `~/Downloads` (configured in Firejail profile)
- AI tools file access limited to bound workspace directories
- Logs: `cat /var/log/apparmor/violations.log`

---

## 11. Wallpaper Issues

**Symptoms**: Black background, wallpaper not changing, transition stuck, video wallpaper stuttering.

**Solutions**:
- Check swww daemon: `pgrep swww-daemon` or restart with `swww-daemon &`
- Manual wallpaper set: `swww img /path/to/wallpaper.png`
- For mpvpaper issues: `mpvpaper -f` to check output
- Verify wallpaper directory: `ls ~/Pictures/wallpapers/`
- Check backend conflicts: only one backend per monitor should be active
- Kill stuck backends: `pkill mpvpaper; pkill swww-daemon; swww-daemon &`

---

## 12. Installer Re-Run Issues

**Symptoms**: Installer repeating completed modules, state file corrupted, modules running out of order.

**Solutions**:
- Check state file: `cat ~/.local/share/hypr-setup/state.json | jq .`
- Reset specific module: edit state.json, change module status to `"pending"`
- Full reset: `rm ~/.local/share/hypr-setup/state.json`
- Check installer log: `tail -50 ~/.local/share/hypr-setup/install.log`
- Run single module: `./install.sh --only <module-name>`

---

## General Tips

- **Logs location**: `~/.local/share/hypr-setup/install.log`
- **State file**: `~/.local/share/hypr-setup/state.json`
- **Hyprland config**: `~/.config/hypr/hyprland.conf`
- **Rerun installer**: `./install.sh` (safe — idempotent, skips completed modules)
- **KDE fallback**: Select "Plasma" from SDDM session menu if Hyprland is broken
HEREDOC

generate_doc "${DOCS_DIR}/TROUBLESHOOTING.md" "TROUBLESHOOTING.md" "${TROUBLESHOOTING_CONTENT}"

# --- Summary ---
generated_count=0
failed_count=0

for doc in README.md ARCHITECTURE.md KEYBINDINGS.md THEMES.md AI-TOOLS.md TROUBLESHOOTING.md; do
    if [[ -f "${DOCS_DIR}/${doc}" ]]; then
        ((generated_count++))
    else
        ((failed_count++))
    fi
done

if [[ ${failed_count} -eq 0 ]]; then
    log_success "Docs: All ${generated_count} documentation files generated successfully"
else
    log_warn "Docs: ${generated_count} generated, ${failed_count} failed"
fi

log_success "Docs: Module completed"
exit 0
