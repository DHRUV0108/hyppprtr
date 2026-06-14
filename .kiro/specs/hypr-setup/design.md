# Design Document: Hypr-Setup

## Overview

Hypr-Setup is a modular Bash installer that provisions a complete Hyprland-based development environment on Arch Linux (HP EliteBook 840 G1). The system is designed as a pipeline of independent, idempotent modules orchestrated by a master installer script. Each module handles a discrete responsibility — from kernel installation through AI harness deployment — and communicates status through a shared state file.

The architecture enforces three guiding constraints:
1. **Language Policy**: Only C/C++/Rust/Zig binaries run on the host. Python/Node tools are containerized via rootless Podman.
2. **Zero-Trust Security**: All untrusted processes (browsers, AI agents) run under AppArmor + Firejail. Network defaults to deny-all via firewalld.
3. **Idempotency**: Every module checks state before acting, making re-runs safe after partial failures.

Two custom Rust components are built from source during installation:
- **Theme Engine** (`hypr-theme`): CLI that switches 20 themes across all desktop components in under 3 seconds.
- **Ratatui TUI** (`hypr-dash`): Real-time system monitor showing thermals, security events, and AI agent status.

A KDE Plasma 6 session is installed as a fallback desktop, with theme synchronization from the Hyprland environment.

## Architecture

### High-Level System Diagram

```mermaid
graph TB
    subgraph "Master Installer (install.sh)"
        CLI[CLI Parser] --> Orchestrator[Module Orchestrator]
        Orchestrator --> StateManager[State Manager]
        Orchestrator --> Logger[Logger]
    end

    subgraph "Installation Modules (modules/)"
        M01[01-preflight.sh]
        M02[02-kernel.sh]
        M03[03-base-packages.sh]
        M04[04-hyprland-config.sh]
        M05[05-theme-engine.sh]
        M06[06-wallpaper.sh]
        M07[07-shell.sh]
        M08[08-apps.sh]
        M09[09-dev.sh]
        M10[10-ai-harness.sh]
        M11[11-dashboard.sh]
        M12[12-notifications.sh]
        M13[13-optimization.sh]
        M14[14-touchscreen.sh]
        M15[15-display.sh]
        M16[16-security.sh]
        M17[17-docs.sh]
        M18[18-kde-fallback.sh]
        M19[19-skills.sh]
        M20[20-verify.sh]
    end

    subgraph "Custom Rust Components"
        TE[Theme Engine<br/>hypr-theme CLI]
        TUI[Ratatui TUI<br/>hypr-dash]
        MCP[MCP Server<br/>hypr-mcp]
        SD[Semantic Daemon<br/>hypr-semantic]
    end

    subgraph "Security Layer"
        AA[AppArmor Profiles]
        FJ[Firejail Profiles]
        FW[firewalld Rules]
        PM[Rootless Podman]
    end

    subgraph "Runtime Services"
        Hyprland[Hyprland Compositor]
        Waybar[Waybar]
        SwayNC[SwayNC Notifications]
        Kanshi[kanshi Display Manager]
        SWWW[swww/mpvpaper/Hyprwinwrap]
    end

    Orchestrator --> M01 --> M02 --> M03 --> M04 --> M05
    M05 --> M06 --> M07 --> M08 --> M09 --> M10
    M10 --> M11 --> M12 --> M13 --> M14 --> M15
    M15 --> M16 --> M17 --> M18 --> M19 --> M20

    M05 -.->|builds| TE
    M11 -.->|builds| TUI
    M10 -.->|builds| MCP
    M11 -.->|builds| SD
    M16 -.->|deploys| AA & FJ & FW
```

### Module Execution Flow

```mermaid
sequenceDiagram
    participant User
    participant Installer as install.sh
    participant State as state.json
    participant Module as Module N
    participant Log as install.log

    User->>Installer: ./install.sh [--skip|--only <modules>]
    Installer->>Installer: Parse CLI flags, validate module names
    Installer->>State: Load previous state (if exists)
    Installer->>User: Display banner + execution plan

    loop For each module in execution plan
        Installer->>State: Check if module already completed
        alt Module completed
            Installer->>Log: Log skip (idempotent)
        else Module not completed
            Installer->>Module: Source and execute module
            Module->>Log: Write timestamped output
            alt Module succeeds
                Module-->>Installer: exit 0
                Installer->>State: Mark module completed
            else Module fails
                Module-->>Installer: exit non-zero
                Installer->>State: Mark module failed
                Installer->>Log: Log error + exit code
            end
        end
    end

    Installer->>User: Display summary report
```

### Language Policy Enforcement

```mermaid
graph LR
    subgraph "Host (Bare Metal)"
        direction TB
        Bash[Bash Scripts<br/>Installer]
        Rust[Rust Binaries<br/>Theme Engine, TUI, MCP, Semantic]
        C[C/C++ Tools<br/>llm.c, llama2.c]
        System[System Tools<br/>Compiled CLI replacements]
    end

    subgraph "Containers (Rootless Podman)"
        direction TB
        Python[Python Runtimes<br/>CrewAI, LangGraph, Aider]
        Node[Node.js Runtimes<br/>Any Node-based tools]
        Agents[AI Agent Frameworks<br/>OpenHands]
    end

    Host -->|"Only C/C++/Rust/Zig + Bash"| Bash
    Containers -->|"Python/Node isolated"| Python

    style Host fill:#1a1a2e,color:#fff
    style Containers fill:#16213e,color:#fff
```

## Components and Interfaces

### 1. Master Installer (`install.sh`)

**Responsibilities:**
- CLI argument parsing (`--skip`, `--only`, module validation)
- Module discovery from `modules/` directory
- Sequential execution with error handling (continue-on-failure)
- State persistence and idempotent resume
- Colored terminal output and logging

**Interface:**
```bash
# Entry point
./install.sh [--skip <module1,module2,...>] [--only <module1,module2,...>]

# Internal functions exposed to modules
log_info "message"      # Blue, timestamped
log_success "message"   # Green, timestamped
log_warn "message"      # Yellow, timestamped
log_error "message"     # Red, timestamped
state_set "key" "value" # Update state.json
state_get "key"         # Read state.json
check_pkg "package"     # Check if package installed
install_pkg "package"   # Install with error handling
```

### 2. State Manager

**Responsibilities:**
- Read/write `~/.local/share/hypr-setup/state.json`
- Track per-module status: `completed`, `failed`, `skipped`, `pending`
- Store hardware detection results
- Enable idempotent re-runs

**State File Schema:**
```json
{
  "version": "1.0.0",
  "started_at": "2024-01-15T10:30:00Z",
  "hardware": {
    "cpu_arch": "x86_64",
    "gpu_model": "Intel HD Graphics 4400",
    "disk_free_gb": 120,
    "has_touchscreen": true,
    "has_camera": true,
    "model": "HP EliteBook 840 G1"
  },
  "modules": {
    "preflight": { "status": "completed", "timestamp": "..." },
    "kernel": { "status": "completed", "timestamp": "..." },
    "base-packages": { "status": "failed", "error": "...", "timestamp": "..." }
  }
}
```

### 3. Theme Engine (`hypr-theme`)

**Responsibilities:**
- Apply one of 20 themes (10 community + 10 Material You) across all components
- Update: Hyprland borders, Waybar, Ghostty, Warp, Kitty, GTK, icons, cursors, fonts, wallpaper, notification sounds
- Persist active theme and restore on login
- Regenerate Material You variants via Matugen
- Synchronize KDE Plasma theme

**Interface:**
```bash
# CLI
hypr-theme apply <theme-name>     # Apply theme
hypr-theme list                    # List available themes
hypr-theme current                 # Show active theme
hypr-theme generate <wallpaper>    # Generate Material You variant

# Exit codes
# 0 = success
# 1 = invalid theme name
# 2 = asset missing (falls back to Catppuccin)
```

**Internal Architecture:**
```mermaid
graph TD
    CLI[CLI Parser] --> Resolver[Theme Resolver]
    Resolver --> |valid| Applicator[Theme Applicator]
    Resolver --> |invalid| ErrExit[Exit 1 + list themes]

    Applicator --> Hypr[Hyprland Colors]
    Applicator --> WB[Waybar CSS]
    Applicator --> Term[Terminal Configs<br/>Ghostty/Warp/Kitty]
    Applicator --> GTK[GTK + Icons + Cursor]
    Applicator --> Wall[Wallpaper via swww]
    Applicator --> Sound[Notification Sounds]
    Applicator --> Star[Starship Palette]
    Applicator --> KDE[KDE Plasma Sync]

    Applicator --> Persist[Persist to config]
    Applicator --> Confirm[Exit 0 + print name]

    subgraph "Fallback"
        AssetCheck{Asset exists?}
        AssetCheck -->|no| Fallback[Apply Catppuccin<br/>Log warning]
    end
```

### 4. Ratatui TUI (`hypr-dash`)

**Responsibilities:**
- Real-time system metrics (1s refresh): CPU thermals, memory, disk I/O, network
- AppArmor security event log (last 100 entries, newest-first)
- AI agent container status + inference speed (2s refresh)
- Initial render under 500ms

**Interface:**
```bash
hypr-dash              # Launch TUI
hypr-dash --headless   # Output JSON snapshot (for testing)
```

### 5. MCP Server (`hypr-mcp`)

**Responsibilities:**
- AI tool orchestration via Model Context Protocol
- Bridge between AI coding assistants and local tools
- Manage tool invocations for Kiro CLI and Claude Code

**Interface:**
- Listens on localhost Unix socket
- MCP JSON-RPC protocol over stdio/socket

### 6. Semantic Daemon (`hypr-semantic`)

**Responsibilities:**
- Watch Obsidian vault for note changes
- Compute semantic similarity via local LLM
- Generate bidirectional links within 5s of save
- Retry LLM connection every 30s if unavailable

**Interface:**
- Systemd user service
- Communicates with LLM via localhost HTTP API
- Reads/writes markdown files in `~/second-brain/`

### 7. Security Layer Components

| Component | Scope | Configuration |
|-----------|-------|---------------|
| AppArmor | Browsers, AI agents, containers | Enforcing profiles, deny filesystem escape |
| Firejail | Browsers, host AI tools | Restrict to `~/Downloads` + app config |
| firewalld | System-wide | Default-deny, allow DNS/HTTP/HTTPS/SSH out |
| Rootless Podman | All containers | No-root, network isolation for AI |

### 8. Wallpaper System

| Backend | Use Case | Manager |
|---------|----------|---------|
| swww | Static images, animated transitions | Default/fallback |
| mpvpaper | Video wallpapers | Optional |
| Hyprwinwrap | GLSL shaders, app-as-wallpaper | Optional |

**Interface:**
- Rofi picker for selection (thumbnails ≤256x256)
- Per-monitor assignment
- Automatic backend switching (kill previous, start new)

### 9. Display Manager (kanshi)

**Profiles:**
- `laptop-only`: Internal display, full workspace set
- `laptop+one-external`: Dual display, split workspaces
- `laptop+two-external`: Triple display, distributed workspaces
- `lid-closed-docked`: External only, all workspaces migrated
- `fallback`: Mirror mode for unrecognized displays

### 10. Verification Suite (`scripts/verify.sh`)

**Responsibilities:**
- Read state.json to determine installed modules
- Execute component-specific checks (30s timeout per check)
- Hardware-dependent checks skipped if hardware absent
- Output terminal report card (✓/✗/⊘)
- Write JSON report to verification-report.json
- Include remediation suggestions for failures

## Data Models

### State File (`~/.local/share/hypr-setup/state.json`)

```typescript
interface InstallerState {
  version: string;              // Semantic version of state format
  started_at: string;           // ISO 8601 timestamp
  completed_at?: string;        // ISO 8601 timestamp
  hardware: HardwareInfo;
  modules: Record<string, ModuleStatus>;
}

interface HardwareInfo {
  cpu_arch: string;             // e.g., "x86_64"
  gpu_model: string;            // e.g., "Intel HD Graphics 4400"
  disk_free_gb: number;
  has_touchscreen: boolean;
  has_camera: boolean;
  model: string;                // e.g., "HP EliteBook 840 G1"
}

interface ModuleStatus {
  status: "completed" | "failed" | "skipped" | "pending";
  timestamp: string;            // ISO 8601
  error?: string;               // Present when status is "failed"
  exit_code?: number;           // Non-zero for failures
}
```

### Theme Configuration (`~/.config/hypr-setup/theme.toml`)

```toml
[active]
name = "catppuccin"
variant = "mocha"
applied_at = "2024-01-15T10:30:00Z"

[paths]
themes_dir = "/usr/share/hypr-setup/themes/"
wallpapers_dir = "~/Pictures/wallpapers/"
matugen_cache = "~/.cache/hypr-setup/matugen/"

[fallback]
theme = "catppuccin"
variant = "mocha"
```

### Theme Definition (`themes/<name>/theme.toml`)

```toml
[meta]
name = "catppuccin"
variant = "mocha"
source = "community"  # or "material-you"
wallpaper_backend = "swww"

[colors]
background = "#1e1e2e"
foreground = "#cdd6f4"
accent = "#89b4fa"
surface = "#313244"
error = "#f38ba8"
# ... full palette

[assets]
gtk_theme = "Catppuccin-Mocha-Standard-Blue-Dark"
icon_pack = "Papirus-Dark"
cursor_theme = "Catppuccin-Mocha-Blue-Cursors"
cursor_size = 24
font_family = "JetBrains Mono Nerd Font"
font_size = 11
wallpaper = "catppuccin-mocha.png"
notification_sound = "catppuccin-notify.ogg"
```

### Containerized Tools Manifest (`~/.local/share/hypr-setup/containerized-tools.json`)

```json
{
  "version": "1.0.0",
  "tools": [
    {
      "name": "aider",
      "runtime": "python",
      "container_image": "hypr-setup/aider:latest",
      "network": "localhost-only",
      "bind_mounts": [
        { "host": "~/projects", "container": "/workspace", "mode": "rw" }
      ],
      "pass_store_access": true
    },
    {
      "name": "crewai",
      "runtime": "python",
      "container_image": "hypr-setup/crewai:latest",
      "network": "localhost-only",
      "bind_mounts": [
        { "host": "~/projects", "container": "/workspace", "mode": "rw" }
      ],
      "pass_store_access": true
    }
  ]
}
```

### Verification Report (`~/.local/share/hypr-setup/verification-report.json`)

```json
{
  "version": "1.0.0",
  "timestamp": "2024-01-15T11:00:00Z",
  "results": [
    {
      "component": "hyprland",
      "status": "pass",
      "duration_ms": 2100
    },
    {
      "component": "touchscreen",
      "status": "skipped",
      "reason": "hardware not detected"
    },
    {
      "component": "docker-rootless",
      "status": "fail",
      "error": "permission denied on /run/user/1000/docker.sock",
      "remediation": "Run: systemctl --user enable --now docker.service"
    }
  ],
  "summary": {
    "pass": 15,
    "fail": 1,
    "skipped": 2
  }
}
```

### Installer Log Format (`~/.local/share/hypr-setup/install.log`)

```
[2024-01-15T10:30:00Z] [INFO]  Starting hypr-setup installer v1.0.0
[2024-01-15T10:30:01Z] [INFO]  Hardware: HP EliteBook 840 G1, x86_64, Intel HD 4400
[2024-01-15T10:30:01Z] [INFO]  Disk: 120GB free
[2024-01-15T10:30:02Z] [INFO]  Module: preflight — starting
[2024-01-15T10:30:05Z] [OK]    Module: preflight — completed
[2024-01-15T10:30:06Z] [INFO]  Module: kernel — starting
[2024-01-15T10:31:20Z] [WARN]  Package linux-cachyos: retrying download...
[2024-01-15T10:32:00Z] [OK]    Module: kernel — completed
[2024-01-15T10:32:01Z] [ERROR] Module: base-packages — failed (exit code 1)
```

### Directory Structure

```
hypr-setup/
├── install.sh                          # Entry point
├── lib/
│   ├── common.sh                       # Shared functions (logging, state, pkg mgmt)
│   ├── colors.sh                       # ANSI color definitions
│   └── hardware.sh                     # Hardware detection utilities
├── modules/
│   ├── 01-preflight.sh                 # System validation + backup
│   ├── 02-kernel.sh                    # CachyOS kernel + BORE scheduler
│   ├── 03-base-packages.sh            # Hyprland, Wayland, SDDM, PipeWire
│   ├── 04-hyprland-config.sh          # Compositor config, plugins, keybindings
│   ├── 05-theme-engine.sh             # Build + install hypr-theme (Rust)
│   ├── 06-wallpaper.sh                # swww, mpvpaper, Hyprwinwrap, rofi picker
│   ├── 07-shell.sh                    # Terminals, Zsh, CLI tools, aliases
│   ├── 08-apps.sh                     # Browsers, editors, media, productivity
│   ├── 09-dev.sh                      # mise, Docker, Podman, K8s, cloud CLIs
│   ├── 10-ai-harness.sh              # AI tools, MCP server, containers
│   ├── 11-dashboard.sh               # Ratatui TUI + Obsidian vault
│   ├── 12-notifications.sh           # SwayNC notification center
│   ├── 13-optimization.sh            # TLP, auto-cpufreq, zram, earlyoom, etc.
│   ├── 14-touchscreen.sh             # Hyprgrass, wvkbd, camera
│   ├── 15-display.sh                 # kanshi, multi-monitor, nwg-displays
│   ├── 16-security.sh                # AppArmor, Firejail, firewalld
│   ├── 17-docs.sh                    # Documentation generation
│   ├── 18-kde-fallback.sh            # KDE Plasma 6 + theme sync
│   ├── 19-skills.sh                  # AI skills + Obsidian bookmarks
│   └── 20-verify.sh                  # Post-install verification
├── rust/
│   ├── hypr-theme/                    # Theme Engine (Cargo project)
│   │   ├── Cargo.toml
│   │   └── src/
│   │       ├── main.rs               # CLI entry, argument parsing
│   │       ├── resolver.rs           # Theme lookup and validation
│   │       ├── applicator.rs         # Applies theme to all targets
│   │       ├── targets/
│   │       │   ├── hyprland.rs       # Hyprland border colors
│   │       │   ├── waybar.rs         # Waybar CSS generation
│   │       │   ├── terminals.rs      # Ghostty/Warp/Kitty configs
│   │       │   ├── gtk.rs            # GTK theme + icons + cursor
│   │       │   ├── kde.rs            # KDE Plasma sync
│   │       │   ├── starship.rs       # Starship prompt palette
│   │       │   └── wallpaper.rs      # Wallpaper via swww
│   │       ├── config.rs             # Persistence (theme.toml)
│   │       └── fallback.rs           # Catppuccin fallback logic
│   ├── hypr-dash/                     # Ratatui TUI (Cargo project)
│   │   ├── Cargo.toml
│   │   └── src/
│   │       ├── main.rs
│   │       ├── metrics.rs            # CPU, memory, disk, network
│   │       ├── security.rs           # AppArmor log reader
│   │       ├── ai_agents.rs          # Container status + inference speed
│   │       └── ui.rs                 # Ratatui widgets and layout
│   ├── hypr-mcp/                      # MCP Server (Cargo project)
│   │   ├── Cargo.toml
│   │   └── src/
│   │       ├── main.rs
│   │       ├── protocol.rs           # MCP JSON-RPC handling
│   │       └── tools.rs              # Tool definitions
│   └── hypr-semantic/                 # Semantic Daemon (Cargo project)
│       ├── Cargo.toml
│       └── src/
│           ├── main.rs
│           ├── watcher.rs            # Filesystem watcher for vault
│           ├── embeddings.rs         # LLM interaction for similarity
│           └── linker.rs             # Bidirectional link generator
├── config/
│   ├── hyprland/
│   │   ├── hyprland.conf             # Main compositor config
│   │   ├── animations.conf           # Bezier curves + animation rules
│   │   ├── keybindings.conf          # All key mappings
│   │   ├── windowrules.conf          # Per-app rules
│   │   └── plugins.conf              # Plugin configuration
│   ├── waybar/
│   │   ├── config.jsonc              # Waybar layout
│   │   └── style.css                 # Themed stylesheet
│   ├── swaync/
│   │   ├── config.json               # Notification behavior
│   │   └── style.css                 # Themed stylesheet
│   ├── kanshi/
│   │   └── config                    # Display profiles
│   ├── terminals/
│   │   ├── ghostty.conf
│   │   ├── warp.yaml
│   │   └── kitty.conf
│   ├── shell/
│   │   ├── .zshrc                    # Zsh config with Zinit
│   │   ├── starship.toml             # Prompt config
│   │   └── aliases.zsh               # CLI replacements
│   └── security/
│       ├── apparmor/                  # AppArmor profiles
│       ├── firejail/                  # Firejail profiles
│       └── firewalld/                 # Zone/service definitions
├── themes/
│   ├── catppuccin/theme.toml
│   ├── nord/theme.toml
│   ├── dracula/theme.toml
│   ├── gruvbox/theme.toml
│   ├── tokyo-night/theme.toml
│   ├── rose-pine/theme.toml
│   ├── everforest/theme.toml
│   ├── kanagawa/theme.toml
│   ├── whitesur/theme.toml
│   ├── colloid/theme.toml
│   └── material-you-{01..10}/theme.toml
├── assets/
│   ├── wallpapers/                    # Bundled wallpapers
│   ├── sounds/                        # Notification sounds per theme
│   └── banner.txt                     # ASCII art banner
├── containers/
│   ├── aider/Containerfile
│   ├── crewai/Containerfile
│   ├── langgraph/Containerfile
│   └── openhands/Containerfile
├── scripts/
│   └── verify.sh                      # Verification suite entry
├── docs/                              # Generated documentation
│   ├── README.md
│   ├── ARCHITECTURE.md
│   ├── KEYBINDINGS.md
│   ├── THEMES.md
│   ├── AI-TOOLS.md
│   └── TROUBLESHOOTING.md
└── skills/                            # AI skill files for .kiro/skills/
    ├── system-architecture.md
    ├── theme-switching.md
    ├── container-management.md
    ├── ai-tools.md
    └── dev-workflows.md
```


## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Module Execution Order

*For any* list of modules in the execution plan, the orchestrator shall execute them in the exact sequential order they appear in the `modules/` directory naming scheme (numerical prefix ordering).

**Validates: Requirements 1.1**

### Property 2: Module Filtering Correctness

*For any* valid module set M and any valid `--skip` subset S (where S ⊂ M), the resulting execution plan shall equal M \ S. Similarly, *for any* valid `--only` subset O (where O ⊆ M), the execution plan shall equal O. The computed plan shall never contain modules outside M.

**Validates: Requirements 1.2**

### Property 3: Log Timestamp Format

*For any* log message produced by the installer, the output line shall begin with a valid ISO 8601 timestamp enclosed in brackets (pattern: `[YYYY-MM-DDTHH:MM:SSZ]`).

**Validates: Requirements 1.4**

### Property 4: ANSI Color Severity Mapping

*For any* severity level (info, success, warning, error) and any message string, the formatted output shall contain the ANSI escape code uniquely assigned to that severity level, and different severity levels shall never share the same color code.

**Validates: Requirements 1.5**

### Property 5: Continue-On-Failure Resilience

*For any* module that exits with a non-zero exit code, the orchestrator shall mark that module as failed in the state file and proceed to execute all remaining modules in the plan. The count of executed modules shall equal the total plan size regardless of individual failures.

**Validates: Requirements 1.9, 3.8, 7.7, 9.10, 13.12**

### Property 6: Invalid Module Name Rejection

*For any* string provided to `--skip` or `--only` that does not match a name in the valid module set, the installer shall exit without executing any modules and the error output shall contain the invalid name.

**Validates: Requirements 1.10**

### Property 7: Summary Report Accuracy

*For any* combination of module results (succeeded, failed, skipped), the summary report counts shall satisfy: `succeeded + failed + skipped = total_modules_in_plan`, and each module name shall appear in exactly one category.

**Validates: Requirements 1.11**

### Property 8: Theme Application Correctness

*For any* valid theme definition T containing a color palette and asset references, applying T via the Theme Engine shall produce configuration files for every target (Hyprland, Waybar, Ghostty, Warp, Kitty, GTK, KDE, Starship) where each file contains the color values and asset paths specified in T.

**Validates: Requirements 5.1, 5.4, 5.5, 7.8, 18.2**

### Property 9: Theme Persistence Round-Trip

*For any* valid theme name, persisting the active theme to the configuration file and then reading the configuration shall return the identical theme name and variant.

**Validates: Requirements 5.7**

### Property 10: Invalid Theme Name Rejection

*For any* string that does not match one of the 20 valid theme names, the Theme Engine shall exit with a non-zero code, and the error output shall contain both the invalid input and the complete list of valid theme names.

**Validates: Requirements 5.8**

### Property 11: Missing Asset Fallback

*For any* theme whose asset file(s) are missing from the filesystem, the Theme Engine shall apply the Catppuccin theme instead, log a warning containing the missing asset path, and exit with code 0 (graceful degradation, not crash).

**Validates: Requirements 5.9**

### Property 12: Wallpaper Interval Validation

*For any* slideshow interval value, the wallpaper system shall accept intervals ≥ 60 seconds and reject intervals < 60 seconds. No slideshow shall be started with an interval below the minimum.

**Validates: Requirements 6.5**

### Property 13: Wallpaper Backend Exclusivity

*For any* monitor in a multi-display configuration, at most one wallpaper backend (swww, mpvpaper, or Hyprwinwrap) shall be active at any time. When switching backends on a monitor, the previously active backend process shall be terminated before the new backend starts.

**Validates: Requirements 6.7, 6.9**

### Property 14: Shell Alias Correctness

*For any* defined alias mapping (legacy command → modern replacement), resolving the alias in the configured shell shall produce the modern tool's binary path. No alias shall resolve to the legacy binary.

**Validates: Requirements 7.5**

### Property 15: Language Policy Enforcement

*For any* tool in the containerized tools manifest that declares a Python or Node.js runtime requirement, the tool shall have a `container_image` defined and shall not have a binary installed directly on the host PATH.

**Validates: Requirements 10.9, 19.1, 19.2**

### Property 16: AppArmor Event Display Ordering

*For any* set of AppArmor security events, the Ratatui TUI shall display at most 100 entries, sorted by timestamp in descending order (newest first). If more than 100 events exist, only the 100 most recent shall be shown.

**Validates: Requirements 11.2**

### Property 17: Semantic Bidirectional Linking

*For any* pair of notes in the Obsidian vault where semantic similarity exceeds the configured threshold, the Semantic Daemon shall generate a link from note A to note B AND a link from note B to note A. Link generation shall be symmetric.

**Validates: Requirements 11.7**

### Property 18: Monitor Workspace Assignment

*For any* recognized monitor (matching a known serial number), the display module shall assign at least 5 dedicated workspaces. For unrecognized monitors, the same minimum of 5 workspaces shall be assigned via the default profile.

**Validates: Requirements 15.4, 15.5**

### Property 19: Idempotent Execution

*For any* state file showing a subset of modules as "completed", re-running the installer shall skip all completed modules and execute only non-completed modules. The final state shall reflect all modules as completed (or failed), with no module executed twice.

**Validates: Requirements 20.3, 20.4, 20.5**

## Error Handling

### Installer-Level Error Strategy

| Scenario | Behavior | Recovery |
|----------|----------|----------|
| Module exits non-zero | Log error + exit code, mark failed, continue | Re-run installer to retry failed modules |
| Invalid CLI flags | Exit immediately with error message | User corrects flags |
| `--skip` + `--only` combined | Exit immediately with mutual exclusivity error | User uses one or the other |
| Invalid module names | Exit immediately listing invalid names | User corrects module names |
| Disk space < 2GB | Warning + user confirmation prompt | User frees space or confirms |
| No network | Preflight fails, installation aborted | User fixes connectivity |
| Not Arch Linux | Preflight fails, installation aborted | User runs on Arch |

### Module-Level Error Patterns

Each module follows a consistent error handling contract:

```bash
# Pattern: Install with continue-on-failure
install_or_skip() {
    local pkg="$1"
    if ! install_pkg "$pkg"; then
        log_warn "Failed to install $pkg — continuing"
        return 0  # Don't abort module
    fi
}

# Pattern: Hardware detection with graceful skip
require_hardware() {
    local device="$1"
    if ! detect_device "$device"; then
        log_info "No $device detected — skipping related configuration"
        state_set "${MODULE}_${device}" "skipped"
        return 1
    fi
}
```

### Theme Engine Errors

| Scenario | Exit Code | Behavior |
|----------|-----------|----------|
| Invalid theme name | 1 | Print valid list to stderr |
| Missing asset | 0 | Fall back to Catppuccin, warn to stderr + log |
| Config write failure | 2 | Print error, no theme change |
| KDE sync failure | 0 | Retain previous KDE settings, log warning |

### Ratatui TUI Resilience

- If a data source (metrics, AppArmor logs, container API) is unavailable, display "⊘ unreachable" indicator for that panel
- Continue refreshing available data sources
- No crash on data source loss

### Semantic Daemon Resilience

- If LLM is unreachable, retry connection every 30 seconds
- Log each retry attempt
- Never block Obsidian vault operations (file watching continues)
- Queue link generation requests until LLM available

### Verification Suite Timeouts

- Each individual check: 30-second timeout
- On timeout: mark as "failed (timeout)", include in report
- Hardware-dependent checks on missing hardware: mark as "skipped"
- Always produce a report, even if all checks fail

## Testing Strategy

### Approach

This project uses a **dual testing approach**:

1. **Property-Based Tests (PBT)**: Validate universal correctness properties across generated inputs. Focused on the pure logic components (module orchestration, theme resolution, state management, configuration generation).

2. **Integration Tests**: Validate side-effect-heavy operations (package installation, service enablement, hardware interaction) using a controlled test environment.

3. **Smoke Tests**: One-shot verification of infrastructure state (services running, packages installed).

### Property-Based Testing Configuration

**Library**: [proptest](https://crates.io/crates/proptest) for Rust components, [bats](https://github.com/bats-core/bats-core) + custom generators for Bash

**Minimum iterations**: 100 per property test

**Tag format**: `Feature: hypr-setup, Property {N}: {property_text}`

### Test Distribution

| Component | PBT | Unit/Example | Integration | Smoke |
|-----------|-----|--------------|-------------|-------|
| Installer CLI parsing | ✓ (Props 1,2,6) | Mutual exclusivity check | — | — |
| State Manager | ✓ (Props 5,7,19) | Resume scenarios | — | — |
| Logger | ✓ (Props 3,4) | — | Log file creation | — |
| Theme Engine | ✓ (Props 8,9,10,11) | Community theme list | Matugen integration | — |
| Wallpaper System | ✓ (Props 12,13) | Backend fallback | rofi picker | — |
| Shell Module | ✓ (Prop 14) | — | Tool installation | Atuin encryption |
| AI Harness | ✓ (Prop 15) | — | Container creation | Tool startup |
| Ratatui TUI | ✓ (Prop 16) | Unreachable indicator | Metric collection | — |
| Semantic Daemon | ✓ (Prop 17) | LLM retry behavior | Vault watching | — |
| Display Module | ✓ (Prop 18) | Lid close handling | Hot-plug detection | — |
| Preflight/Kernel | — | Backup creation | System checks | Pacman, network |
| Security Layer | — | — | AppArmor enforcement | firewalld active |
| Optimization | — | — | Service config | Services enabled |
| Documentation | — | — | File generation | — |

### Rust Test Organization (Theme Engine example)

```rust
// rust/hypr-theme/tests/properties.rs
use proptest::prelude::*;

// Feature: hypr-setup, Property 8: Theme Application Correctness
proptest! {
    #![proptest_config(ProptestConfig::with_cases(100))]
    #[test]
    fn theme_application_writes_correct_colors(
        theme in valid_theme_strategy()
    ) {
        let result = apply_theme(&theme);
        assert!(result.is_ok());
        for target in Target::all() {
            let config = read_target_config(target);
            for color in theme.palette.values() {
                assert!(config.contains(color));
            }
        }
    }
}

// Feature: hypr-setup, Property 9: Theme Persistence Round-Trip
proptest! {
    #![proptest_config(ProptestConfig::with_cases(100))]
    #[test]
    fn theme_persistence_round_trip(
        theme_name in valid_theme_name_strategy()
    ) {
        persist_theme(&theme_name);
        let loaded = load_persisted_theme();
        assert_eq!(theme_name, loaded.name);
    }
}
```

### Bash Test Organization (Installer logic)

```bash
# tests/test_orchestrator.bats
# Feature: hypr-setup, Property 2: Module Filtering Correctness

@test "skip flag removes modules from plan" {
    local modules=("preflight" "kernel" "base-packages" "shell")
    local skip=("kernel" "shell")
    local result=$(compute_plan "${modules[@]}" "--skip" "${skip[@]}")
    assert_equal "$result" "preflight base-packages"
}

# Property tests use random generation
@test "property: skip produces subset of full module list" {
    for i in $(seq 1 100); do
        local random_skip=$(random_subset "$ALL_MODULES")
        local plan=$(compute_plan "$ALL_MODULES" "--skip" "$random_skip")
        # Verify plan ∩ skip = ∅
        assert_no_intersection "$plan" "$random_skip"
        # Verify plan ∪ skip = ALL_MODULES
        assert_union_equals "$plan" "$random_skip" "$ALL_MODULES"
    done
}
```

### Test Environments

- **Unit/PBT**: Run locally, no system dependencies
- **Integration**: Arch Linux VM or container (mock hardware for EliteBook-specific tests)
- **Smoke**: Target hardware (HP EliteBook 840 G1) or equivalent

