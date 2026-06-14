# Implementation Plan: Hypr-Setup

## Overview

This plan implements the Hypr-Setup modular Bash installer for a complete Hyprland-based development environment on Arch Linux (HP EliteBook 840 G1). Implementation proceeds from core framework and shared libraries, through each installer module, custom Rust components, configuration assets, and concludes with testing and verification. Each task builds incrementally on prior work.

## Tasks

- [x] 1. Project scaffolding and shared libraries
  - [x] 1.1 Create project directory structure and entry point
    - Create top-level `install.sh` (executable, `#!/bin/bash`)
    - Create directories: `lib/`, `modules/`, `rust/`, `config/`, `themes/`, `assets/`, `containers/`, `scripts/`, `docs/`, `skills/`
    - Create `assets/banner.txt` with ASCII art
    - _Requirements: 1.1, 20.1, 20.2_

  - [x] 1.2 Implement shared library `lib/colors.sh`
    - Define ANSI escape code variables for info (blue), success (green), warning (yellow), error (red)
    - Export color reset code
    - _Requirements: 1.5_

  - [x] 1.3 Implement shared library `lib/common.sh`
    - Implement `log_info`, `log_success`, `log_warn`, `log_error` functions with ISO 8601 timestamps
    - Implement `state_set`, `state_get` for reading/writing `~/.local/share/hypr-setup/state.json`
    - Implement `check_pkg`, `install_pkg`, `install_or_skip` helper functions
    - Create log directory `~/.local/share/hypr-setup/` if absent
    - _Requirements: 1.4, 1.5, 1.9, 20.3, 20.4_

  - [x] 1.4 Implement shared library `lib/hardware.sh`
    - Implement hardware detection: CPU arch, GPU model, disk free space, touchscreen presence, camera presence, laptop model
    - Store results in state.json under `hardware` key
    - _Requirements: 1.7, 2.3_

  - [x] 1.5 Implement CLI parser and module orchestrator in `install.sh`
    - Parse `--skip <modules>` and `--only <modules>` flags
    - Validate mutual exclusivity of `--skip` and `--only`
    - Validate module names against `modules/` directory listing
    - Discover and sort modules by numeric prefix
    - Display banner and execution plan summary
    - Implement sequential execution loop with continue-on-failure
    - Implement idempotent resume: skip modules marked completed in state.json
    - Display summary report at end (succeeded/failed/skipped counts and names)
    - _Requirements: 1.1, 1.2, 1.3, 1.6, 1.8, 1.9, 1.10, 1.11, 20.3, 20.5_

  - [x] 1.6 Write property tests for installer CLI and orchestrator (Bash/bats)
    - **Property 1: Module Execution Order** — verify sequential numeric-prefix ordering
    - **Property 2: Module Filtering Correctness** — `--skip` produces M \ S, `--only` produces O
    - **Property 5: Continue-On-Failure Resilience** — all modules execute regardless of failures
    - **Property 6: Invalid Module Name Rejection** — invalid names abort with error listing names
    - **Property 7: Summary Report Accuracy** — succeeded + failed + skipped = total
    - **Property 19: Idempotent Execution** — completed modules skipped, non-completed executed
    - **Validates: Requirements 1.1, 1.2, 1.3, 1.9, 1.10, 1.11, 20.3, 20.5**

  - [x] 1.7 Write property tests for logger (Bash/bats)
    - **Property 3: Log Timestamp Format** — all log lines begin with ISO 8601 in brackets
    - **Property 4: ANSI Color Severity Mapping** — each severity has unique color code
    - **Validates: Requirements 1.4, 1.5**

- [x] 2. Checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

- [x] 3. Installer modules: preflight through base packages
  - [x] 3.1 Implement `modules/01-preflight.sh`
    - Verify Arch Linux (pacman query exit 0)
    - Verify network connectivity (archlinux.org, 10s timeout)
    - Verify 50GB free disk space on root
    - Backup existing Hyprland configs if present
    - Abort on any preflight failure with logged reason
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5_

  - [x] 3.2 Implement `modules/02-kernel.sh`
    - Add CachyOS repositories to pacman.conf
    - Install linux-cachyos kernel with BORE scheduler
    - Install cachyos-settings
    - Update bootloader (GRUB or systemd-boot)
    - Handle unsupported bootloaders gracefully (skip + warn)
    - Handle kernel install failure (preserve existing, report)
    - _Requirements: 2.6, 2.7, 2.8, 2.9, 2.10, 2.11_

  - [x] 3.3 Implement `modules/03-base-packages.sh`
    - Install Hyprland, xdg-desktop-portal-hyprland, qt5/6-wayland, polkit-kde-agent
    - Install SDDM with macOS-style theme
    - Install PipeWire, WirePlumber, PipeWire-Pulse
    - Install desktop utilities (brightnessctl, playerctl, wl-clipboard, grim, slurp, swappy)
    - Enable sddm.service
    - Verify Hyprland headless launch (10s timeout)
    - Continue on individual package failures
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8_

- [x] 4. Hyprland configuration and theming modules
  - [x] 4.1 Implement `modules/04-hyprland-config.sh`
    - Deploy `config/hyprland/hyprland.conf` with blur, rounded corners, shadows
    - Deploy `config/hyprland/animations.conf` with spring-based animations <300ms, 3+ bezier curves
    - Deploy `config/hyprland/keybindings.conf` (SUPER modifier, 10 workspaces, tiling, plugin toggles)
    - Deploy `config/hyprland/windowrules.conf` (floating dialogs, PiP, per-app opacity)
    - Deploy `config/hyprland/plugins.conf`
    - Install plugins via hyprpm: Hyprglass, Hyprtrails, Hyprspace, Hyprexpo, Hyprbars, hypr-dynamic-cursors, Hyprfocus, Hyprwinwrap
    - Handle plugin load failures gracefully
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7_

  - [x] 4.2 Create Hyprland configuration files in `config/hyprland/`
    - Write `hyprland.conf`, `animations.conf`, `keybindings.conf`, `windowrules.conf`, `plugins.conf`
    - _Requirements: 4.1, 4.2, 4.3, 4.5, 4.6_

  - [x] 4.3 Implement `modules/05-theme-engine.sh`
    - Build `rust/hypr-theme` from source using cargo
    - Install binary to `~/.local/bin/hypr-theme`
    - Deploy 20 theme definitions to `/usr/share/hypr-setup/themes/`
    - Run Matugen to generate 10 Material You variants
    - _Requirements: 5.1, 5.2, 5.3_

  - [x] 4.4 Implement `modules/06-wallpaper.sh`
    - Install swww, mpvpaper, Hyprwinwrap
    - Deploy bundled wallpapers to `~/Pictures/wallpapers/`
    - Configure rofi wallpaper picker with thumbnail generation (≤256x256)
    - Configure random/slideshow mode (default 15min, min 60s)
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 6.8, 6.9_

- [x] 5. Theme Engine Rust implementation
  - [x] 5.1 Create `rust/hypr-theme/Cargo.toml` and project structure
    - Initialize Cargo project with dependencies: clap, toml, serde, walkdir, chrono
    - Create `src/` with module files: `main.rs`, `resolver.rs`, `applicator.rs`, `config.rs`, `fallback.rs`
    - Create `src/targets/` directory with per-target modules
    - _Requirements: 5.1_

  - [x] 5.2 Implement CLI entry point and theme resolver (`main.rs`, `resolver.rs`)
    - Parse subcommands: `apply <name>`, `list`, `current`, `generate <wallpaper>`
    - Resolve theme name against 20 valid themes
    - Exit code 1 + valid list on invalid name
    - _Requirements: 5.1, 5.8, 5.10_

  - [x] 5.3 Implement theme applicator and target modules (`applicator.rs`, `targets/`)
    - Apply colors/assets to: Hyprland borders, Waybar CSS, Ghostty, Warp, Kitty, GTK+icons+cursor, Starship, wallpaper via swww
    - Implement KDE Plasma sync in `targets/kde.rs`
    - Complete full switch within 3s target
    - _Requirements: 5.4, 5.5, 5.6, 7.8, 18.2, 21.2_

  - [x] 5.4 Implement config persistence and fallback logic (`config.rs`, `fallback.rs`)
    - Persist active theme to `~/.config/hypr-setup/theme.toml`
    - Restore theme on login
    - Implement Catppuccin fallback when assets missing (exit 0, warn to stderr + log)
    - _Requirements: 5.7, 5.9_

  - [x] 5.5 Write property tests for Theme Engine (Rust/proptest)
    - **Property 8: Theme Application Correctness** — all targets updated with theme colors/assets
    - **Property 9: Theme Persistence Round-Trip** — persist then load returns same name
    - **Property 10: Invalid Theme Name Rejection** — invalid name → exit non-zero + valid list
    - **Property 11: Missing Asset Fallback** — missing asset → Catppuccin applied, warning logged, exit 0
    - **Validates: Requirements 5.1, 5.4, 5.5, 5.7, 5.8, 5.9, 7.8, 18.2**

- [x] 6. Checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

- [x] 7. Shell, apps, and developer environment modules
  - [x] 7.1 Implement `modules/07-shell.sh`
    - Install Ghostty, Warp, Kitty
    - Set Zsh as default shell, configure Zinit with turbo-mode plugins
    - Configure Starship prompt with theme palette
    - Install all CLI replacements (eza, bat, fd, ripgrep, fzf, zoxide, btop, lazygit, lazydocker, yazi, dust, procs, tldr, glow, just, mise, delta, atuin)
    - Configure shell aliases (ls→eza, cat→bat, find→fd, grep→ripgrep, du→dust, ps→procs, top→btop, diff→delta)
    - Configure Atuin with local encryption
    - Deploy `config/shell/.zshrc`, `config/shell/starship.toml`, `config/shell/aliases.zsh`
    - _Requirements: 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 7.7, 7.8_

  - [x] 7.2 Create shell configuration files in `config/shell/`
    - Write `.zshrc` (Zinit setup, plugin loading, aliases sourcing)
    - Write `starship.toml` (theme-aware palette)
    - Write `aliases.zsh` (legacy→modern mappings)
    - _Requirements: 7.2, 7.3, 7.5_

  - [x] 7.3 Implement `modules/08-apps.sh`
    - Install browsers: Zen Browser, Thorium
    - Install editors: Zed, VS Code + Continue.dev, Neovim + LazyVim
    - Install productivity: Obsidian, Thunar, Yazi
    - Install media: mpv, imv, Zathura
    - Install screenshot: hyprshot
    - Verify each binary on PATH
    - Skip unavailable packages with warning
    - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5, 8.7, 8.8_

  - [x] 7.4 Implement `modules/09-dev.sh`
    - Install mise with Node.js, Python, Go, Rust, Java plugins
    - Install Docker, Docker Compose, configure rootless Docker
    - Install Podman
    - Install kubectl, k9s, helm
    - Install Terraform, Ansible, Act
    - Install AWS CLI, Supabase CLI, PocketBase
    - Configure git with delta + GPG signing
    - Generate ed25519 SSH key if missing
    - Verify rootless Docker with test container
    - Continue on individual failures
    - _Requirements: 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9, 9.10, 9.11_

  - [x] 7.5 Write property tests for shell alias correctness (Bash/bats)
    - **Property 14: Shell Alias Correctness** — each alias resolves to modern tool binary, not legacy
    - **Validates: Requirements 7.5**

  - [x] 7.6 Write property tests for wallpaper system (Bash/bats)
    - **Property 12: Wallpaper Interval Validation** — intervals ≥60s accepted, <60s rejected
    - **Property 13: Wallpaper Backend Exclusivity** — only one backend active per monitor
    - **Validates: Requirements 6.5, 6.7, 6.9**

- [x] 8. AI Harness and Dashboard modules
  - [x] 8.1 Implement `modules/10-ai-harness.sh`
    - Configure GPG pass store for API keys
    - Install Ollama, compile llm.c and llama2.c
    - Install Kiro CLI, Claude Code on host
    - Build Podman container images for Aider, CrewAI, LangGraph, OpenHands
    - Configure containers with localhost-only networking and workspace bind mounts
    - Configure container access to pass store (read-only bind)
    - Run smoke tests (30s timeout per tool)
    - _Requirements: 10.1, 10.2, 10.3, 10.4, 10.5, 10.6, 10.7, 10.8, 10.9, 10.10, 10.11_

  - [x] 8.2 Create container definitions in `containers/`
    - Write `containers/aider/Containerfile`
    - Write `containers/crewai/Containerfile`
    - Write `containers/langgraph/Containerfile`
    - Write `containers/openhands/Containerfile`
    - _Requirements: 10.5, 10.6, 10.9, 19.2_

  - [x] 8.3 Implement `rust/hypr-mcp` MCP Server
    - Create `Cargo.toml` with dependencies (serde, serde_json, tokio)
    - Implement MCP JSON-RPC protocol handler (`protocol.rs`)
    - Implement tool definitions for AI orchestration (`tools.rs`)
    - Listen on Unix socket
    - _Requirements: 10.3_

  - [x] 8.4 Implement `rust/hypr-dash` Ratatui TUI
    - Create `Cargo.toml` with dependencies (ratatui, crossterm, sysinfo, tokio)
    - Implement system metrics collection (`metrics.rs`) — CPU thermals, memory, disk I/O, network (1s refresh)
    - Implement AppArmor log reader (`security.rs`) — last 100 entries, newest-first
    - Implement AI agent status panel (`ai_agents.rs`) — container status + inference speed (2s refresh)
    - Implement TUI layout and widgets (`ui.rs`)
    - Implement `--headless` JSON snapshot mode
    - Target initial render <500ms
    - _Requirements: 11.1, 11.2, 11.3, 11.4, 11.8_

  - [x] 8.5 Implement `rust/hypr-semantic` Semantic Daemon
    - Create `Cargo.toml` with dependencies (notify, reqwest, tokio, serde)
    - Implement filesystem watcher for Obsidian vault (`watcher.rs`)
    - Implement LLM interaction for embeddings (`embeddings.rs`) — retry every 30s if unavailable
    - Implement bidirectional link generator (`linker.rs`) — symmetric links within 5s
    - _Requirements: 11.7, 11.9_

  - [x] 8.6 Implement `modules/11-dashboard.sh`
    - Build and install hypr-dash and hypr-semantic from rust/
    - Configure Obsidian vault at `~/second-brain/` with PARA structure
    - Install Obsidian plugins: Homepage, Dataview, Templater, Projects, Kanban
    - Register hypr-semantic as systemd user service
    - _Requirements: 11.1, 11.4, 11.5, 11.6, 11.7_

  - [x] 8.7 Write property tests for Ratatui TUI (Rust/proptest)
    - **Property 16: AppArmor Event Display Ordering** — at most 100 entries, sorted newest-first
    - **Validates: Requirements 11.2**

  - [x] 8.8 Write property tests for Semantic Daemon (Rust/proptest)
    - **Property 17: Semantic Bidirectional Linking** — links are symmetric for above-threshold pairs
    - **Validates: Requirements 11.7**

  - [x] 8.9 Write property tests for Language Policy (Bash/bats)
    - **Property 15: Language Policy Enforcement** — Python/Node tools have container_image, no host PATH binary
    - **Validates: Requirements 10.9, 19.1, 19.2**

- [x] 9. Checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

- [x] 10. Notifications, optimization, touchscreen, display modules
  - [x] 10.1 Implement `modules/12-notifications.sh`
    - Install SwayNC
    - Deploy `config/swaync/config.json` (rounded corners, blur, grouping, 5s auto-dismiss, 300ms animation)
    - Deploy `config/swaync/style.css` (themed to active theme)
    - Configure control center panel (WiFi, BT, brightness, volume, night light, DND, theme, power)
    - Configure notification actions (reply, dismiss, expand)
    - Configure DND mode (suppress alerts, queue for history)
    - Configure 24h notification history (max 100)
    - _Requirements: 12.1, 12.2, 12.3, 12.4, 12.5, 12.6, 12.7_

  - [x] 10.2 Create SwayNC configuration files in `config/swaync/`
    - Write `config.json` and `style.css`
    - _Requirements: 12.1, 12.2, 12.3_

  - [x] 10.3 Implement `modules/13-optimization.sh`
    - Install and configure TLP (charge thresholds 75/80)
    - Install auto-cpufreq (defer governor to TLP)
    - Install thermald
    - Configure zram-generator (zstd, 50% RAM)
    - Install ananicy-cpp, preload, irqbalance
    - Install earlyoom (5% memory, 5% swap)
    - Enable Intel i915 GuC/HuC, install intel-media-driver
    - Apply SSD optimizations (fstrim.timer, noatime, mq-deadline)
    - Verify all services enabled and active
    - Continue on individual failures
    - _Requirements: 13.1, 13.2, 13.3, 13.4, 13.5, 13.6, 13.7, 13.8, 13.9, 13.10, 13.11, 13.12_

  - [x] 10.4 Implement `modules/14-touchscreen.sh`
    - Install Hyprgrass (pinch-to-zoom, three-finger swipe)
    - Install wvkbd (themed to active theme)
    - Configure auto-show/hide for wvkbd (focus → 500ms show, physical key → 300ms hide)
    - Configure v4l2-loopback and cameractrls
    - Configure xdg-desktop-portal-hyprland for screen sharing
    - Skip if no touchscreen/camera detected
    - _Requirements: 14.1, 14.2, 14.3, 14.4, 14.5, 14.6, 14.7_

  - [x] 10.5 Implement `modules/15-display.sh`
    - Install kanshi, nwg-displays
    - Deploy `config/kanshi/config` with profiles: laptop-only, laptop+one-external, laptop+two-external, lid-closed-docked, fallback (mirror)
    - Configure per-monitor workspace assignment (min 5 per monitor)
    - Configure Waybar on all displays (2s update on connect/disconnect)
    - Handle lid close (disable internal)
    - Handle battery mode (reduce external refresh to 60Hz)
    - Handle unrecognized monitors (fallback profile + log)
    - _Requirements: 15.1, 15.2, 15.3, 15.4, 15.5, 15.6, 15.7, 15.8, 15.9, 15.10_

  - [x] 10.6 Create kanshi and Waybar configuration files
    - Write `config/kanshi/config` (all profiles)
    - Write `config/waybar/config.jsonc` and `config/waybar/style.css`
    - _Requirements: 15.1, 15.2_

  - [x] 10.7 Write property tests for Display Module (Rust or Bash/bats)
    - **Property 18: Monitor Workspace Assignment** — recognized and unrecognized monitors get ≥5 workspaces
    - **Validates: Requirements 15.4, 15.5**

- [x] 11. Security, documentation, KDE fallback, skills modules
  - [x] 11.1 Implement `modules/16-security.sh`
    - Install AppArmor, add kernel boot params (`apparmor=1 security=apparmor`)
    - Deploy AppArmor profiles for browsers and AI agents (`config/security/apparmor/`)
    - Configure Firejail profiles for browsers and AI tools (`config/security/firejail/`)
    - Configure rootless Podman as default runtime
    - Configure firewalld default-deny (allow DNS/HTTP/HTTPS/SSH outbound)
    - Deploy firewalld zone/service definitions (`config/security/firewalld/`)
    - Apply AppArmor profiles to AI containers (localhost networking)
    - Verify profiles loaded in enforcing mode, firewalld active
    - _Requirements: 16.1, 16.2, 16.3, 16.4, 16.5, 16.6, 16.7, 8.6, 10.7, 10.8_

  - [x] 11.2 Create security configuration files in `config/security/`
    - Write AppArmor profiles for browsers, AI agents, containers
    - Write Firejail profiles (restrict to ~/Downloads + app config)
    - Write firewalld zone and service definitions
    - _Requirements: 16.1, 16.2, 16.4_

  - [x] 11.3 Implement `modules/17-docs.sh`
    - Generate `docs/README.md`
    - Generate `docs/ARCHITECTURE.md` with Mermaid diagrams
    - Generate `docs/KEYBINDINGS.md` (categorized shortcuts)
    - Generate `docs/THEMES.md` (gallery with palette, source, backend info)
    - Generate `docs/AI-TOOLS.md`
    - Generate `docs/TROUBLESHOOTING.md` (≥10 problem/solution entries)
    - Log and continue on generation failures
    - _Requirements: 17.1, 17.2, 17.3, 17.4, 17.5, 17.6_

  - [x] 11.4 Implement `modules/18-kde-fallback.sh`
    - Install KDE Plasma 6
    - Register Plasma session in SDDM
    - Configure SDDM to list all sessions
    - _Requirements: 21.1, 21.3_

  - [x] 11.5 Implement `modules/19-skills.sh`
    - Create `.kiro/skills/` with ≥16 skill markdown files (≥200 chars each)
    - Cover: system-architecture, theme-switching, container-management, ai-tools, dev-workflows
    - Populate `~/second-brain/Resources/` with categorized bookmark note
    - Create learning path documents (animation, design, AI frameworks)
    - Log and skip on missing tool info
    - _Requirements: 22.1, 22.2, 22.3, 22.4, 22.5_

  - [x] 11.6 Create skill file templates in `skills/`
    - Write `skills/system-architecture.md`, `skills/theme-switching.md`, `skills/container-management.md`, `skills/ai-tools.md`, `skills/dev-workflows.md` (plus additional topic files to reach 16+)
    - _Requirements: 22.1, 22.3_

- [x] 12. Verification suite and final wiring
  - [x] 12.1 Implement `modules/20-verify.sh`
    - Source and execute `scripts/verify.sh`
    - _Requirements: 18.1_

  - [x] 12.2 Implement `scripts/verify.sh` verification suite
    - Read state.json to determine installed modules
    - Verify Hyprland headless launch (10s timeout)
    - Verify systemd services active (SDDM, PipeWire, TLP, Docker)
    - Verify Podman container networking (DNS + HTTP GET, 10s)
    - Verify Theme Engine apply + revert (3s each)
    - Verify touchscreen (if detected): input device, SwayNC running, keybinding parse
    - Skip hardware-dependent checks if hardware absent
    - Enforce 30s timeout per check
    - Output terminal report card (✓/✗/⊘)
    - Write `~/.local/share/hypr-setup/verification-report.json`
    - Include remediation suggestions for failures
    - _Requirements: 18.1, 18.2, 18.3, 18.4, 18.5, 18.6, 18.7, 18.8, 18.9, 18.10, 18.11_

  - [x] 12.3 Create containerized tools manifest
    - Write `~/.local/share/hypr-setup/containerized-tools.json` documenting all containerized tools, runtimes, images, network config, bind mounts
    - _Requirements: 19.4_

  - [x] 12.4 Write integration tests for installer end-to-end flow
    - Test preflight checks in controlled environment
    - Test module skip/resume with state.json manipulation
    - Test verification suite produces valid JSON report
    - _Requirements: 1.1, 1.9, 18.8, 18.9, 20.3_

- [x] 13. Theme definitions and asset files
  - [x] 13.1 Create 10 community theme definition files in `themes/`
    - Write `themes/catppuccin/theme.toml`, `themes/nord/theme.toml`, `themes/dracula/theme.toml`, `themes/gruvbox/theme.toml`, `themes/tokyo-night/theme.toml`, `themes/rose-pine/theme.toml`, `themes/everforest/theme.toml`, `themes/kanagawa/theme.toml`, `themes/whitesur/theme.toml`, `themes/colloid/theme.toml`
    - Each file: meta, full color palette, asset references (GTK, icons, cursor, font, wallpaper, sound)
    - _Requirements: 5.2_

  - [x] 13.2 Create 10 Material You theme placeholders in `themes/`
    - Write `themes/material-you-01/theme.toml` through `themes/material-you-10/theme.toml`
    - Mark source as "material-you", reference generated wallpaper assets
    - _Requirements: 5.3_

  - [x] 13.3 Create terminal configuration files in `config/terminals/`
    - Write `config/terminals/ghostty.conf`, `config/terminals/warp.yaml`, `config/terminals/kitty.conf`
    - Include theme-variable placeholders for Theme Engine to fill
    - _Requirements: 5.4, 7.1_

- [x] 14. Final checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for faster MVP
- Each task references specific requirements for traceability
- Checkpoints ensure incremental validation
- Property tests validate universal correctness properties from the design document
- Bash property tests use bats-core with custom generators (100 iterations min)
- Rust property tests use proptest crate (100 cases min)
- The installer is Bash; the 4 custom components (hypr-theme, hypr-dash, hypr-mcp, hypr-semantic) are Rust
- All modules follow continue-on-failure pattern — individual package failures don't abort modules
- Language policy: Python/Node only in containers, C/C++/Rust/Zig on host

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "1.2"] },
    { "id": 1, "tasks": ["1.3", "1.4"] },
    { "id": 2, "tasks": ["1.5"] },
    { "id": 3, "tasks": ["1.6", "1.7", "3.1", "4.2", "5.1", "7.2", "10.2", "10.6", "11.2", "11.6", "13.1", "13.2", "13.3"] },
    { "id": 4, "tasks": ["3.2", "3.3", "4.1", "5.2", "7.1", "7.3", "7.4", "8.2", "10.1", "10.3", "10.4", "10.5", "11.3", "11.4", "11.5"] },
    { "id": 5, "tasks": ["4.3", "4.4", "5.3", "5.4", "8.1", "8.3", "8.4", "8.5", "8.6", "11.1"] },
    { "id": 6, "tasks": ["5.5", "7.5", "7.6", "8.7", "8.8", "8.9", "10.7", "12.1", "12.2", "12.3"] },
    { "id": 7, "tasks": ["12.4"] }
  ]
}
```
