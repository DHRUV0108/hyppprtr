# Requirements Document

## Introduction

Hypr-Setup is a comprehensive bare-metal Hyprland desktop environment installer for Arch Linux, specifically optimized for the HP EliteBook 840 G1. The installer provisions a complete AI-augmented development command center from a minimal Arch base install, covering the CachyOS kernel with BORE scheduler, Hyprland compositor with macOS-hybrid aesthetics, a 20-theme switching engine, developer tooling, bare-metal AI inference, multi-display support, touchscreen integration, and post-install verification. The system enforces a strict language policy (C/C++/Rust/Zig on host, Python/Node only in containers) and a zero-trust security posture (AppArmor, Firejail, rootless Podman, default-deny firewall).

## Glossary

- **Installer**: The hypr-setup entry point script (install.sh) that orchestrates the full provisioning workflow
- **Preflight_Module**: The subsystem responsible for validating system state before installation begins
- **Package_Manager**: The pacman/yay tooling used to install Arch and AUR packages
- **Kernel_Module**: The subsystem responsible for adding CachyOS repositories and installing the linux-cachyos kernel
- **Compositor**: Hyprland, the dynamic tiling Wayland compositor
- **Theme_Engine**: The custom Rust CLI tool that switches colors, wallpapers, GTK themes, icons, cursors, fonts, and sounds across all desktop components
- **Wallpaper_System**: The subsystem managing static (swww), video (mpvpaper), and shader (Hyprwinwrap) wallpapers
- **Shell_Module**: The subsystem provisioning terminal emulators, shell configuration, and CLI tools
- **App_Module**: The subsystem installing end-user applications (browsers, editors, media viewers)
- **Dev_Module**: The subsystem provisioning developer environments (language managers, containers, cloud tools)
- **AI_Harness**: The sandboxed subsystem managing AI inference tools, MCP servers, and agent frameworks
- **Dashboard**: The Ratatui TUI system monitor and Obsidian second brain knowledge base
- **Ratatui_TUI**: Rust-based terminal UI for real-time system monitoring (CPU thermals, security logs, AI agents, inference speeds)
- **Obsidian_Vault**: The ~/second-brain/ knowledge base with PARA structure and plugin ecosystem
- **Notification_Center**: SwayNC-based notification and control center system
- **Optimization_Module**: The subsystem applying hardware-specific tuning for the HP EliteBook 840 G1
- **Touchscreen_Module**: The subsystem enabling multi-touch gestures, on-screen keyboard, and camera support
- **Display_Module**: The subsystem managing multi-monitor hot-plug, per-monitor workspaces, and lid handling
- **Verification_Suite**: The post-install test harness confirming all components are functional
- **Security_Layer**: The zero-trust subsystem enforcing AppArmor, Firejail, rootless Podman, and firewall rules
- **EliteBook**: HP EliteBook 840 G1 target hardware (Intel HD Graphics 4400, touchscreen, 4th-gen Core i-series)
- **CachyOS_Kernel**: The linux-cachyos kernel with BORE scheduler optimizations
- **SDDM**: Simple Desktop Display Manager used as the login screen
- **Matugen**: Material You color generation tool used by the Theme_Engine to derive palettes from wallpapers
- **MCP_Server**: Custom Rust-based Model Context Protocol server for AI tool orchestration
- **Semantic_Daemon**: Custom Rust daemon connecting the Obsidian vault to a local LLM for semantic linking

## Requirements

### Requirement 1: Project Scaffolding and Master Installer Framework

**User Story:** As a user, I want a single entry point installer with modular architecture, so that I can provision the entire desktop environment or selectively install components.

#### Acceptance Criteria

1. THE Installer SHALL provide an `install.sh` entry point that orchestrates all installation modules in sequential order
2. THE Installer SHALL provide `--skip <module>` and `--only <module>` flags to selectively include or exclude installation modules
3. THE Installer SHALL write all installation output to `~/.local/share/hypr-setup/install.log` with timestamps
4. THE Installer SHALL provide color-coded terminal output (info, success, warning, error) using ANSI escape codes
5. THE Installer SHALL display an ASCII art banner and installation plan summary before beginning work
6. THE Installer SHALL detect the current system state (CPU architecture, GPU model, disk space, hardware model) before beginning installation
7. IF the Installer encounters a non-recoverable error in a module, THEN THE Installer SHALL log the error, skip the failed module, and continue with remaining modules
8. THE Installer SHALL display a summary report upon completion listing succeeded, skipped, and failed modules

### Requirement 2: Preflight Checks and CachyOS Kernel Installation

**User Story:** As a user, I want the installer to validate my system and install an optimized kernel, so that I have a stable foundation before desktop provisioning.

#### Acceptance Criteria

1. WHEN the Installer starts, THE Preflight_Module SHALL verify the system is running Arch Linux with a functional pacman installation
2. WHEN the Installer starts, THE Preflight_Module SHALL verify active network connectivity by reaching a known endpoint
3. WHEN the Installer starts, THE Preflight_Module SHALL verify at least 50GB of free disk space on the target partition
4. IF the Preflight_Module detects existing desktop configuration files, THEN THE Preflight_Module SHALL create a timestamped backup in `~/.config/hypr-setup-backup/`
5. WHEN preflight checks pass, THE Kernel_Module SHALL add the CachyOS repositories to pacman configuration
6. WHEN repositories are configured, THE Kernel_Module SHALL install the linux-cachyos kernel with BORE scheduler
7. WHEN the kernel is installed, THE Kernel_Module SHALL install cachyos-settings for sysctl tuning
8. WHEN the kernel is installed, THE Kernel_Module SHALL update the bootloader configuration (GRUB or systemd-boot) to include the new kernel entry
9. IF the system uses an unsupported bootloader, THEN THE Kernel_Module SHALL report the incompatibility and skip kernel installation

### Requirement 3: Base System Packages and Hyprland Core

**User Story:** As a user, I want Hyprland and essential Wayland components installed, so that I have a functional compositor and display manager.

#### Acceptance Criteria

1. THE Package_Manager SHALL install Hyprland compositor and all required Wayland protocol libraries (xdg-desktop-portal-hyprland, qt5-wayland, qt6-wayland)
2. THE Package_Manager SHALL install polkit-kde-agent for privilege escalation prompts
3. THE Package_Manager SHALL install SDDM display manager with a macOS-inspired theme
4. THE Package_Manager SHALL install PipeWire, WirePlumber, and PipeWire-Pulse for audio management
5. THE Package_Manager SHALL install core desktop utilities: brightnessctl, playerctl, wl-clipboard, grim, slurp, swappy
6. WHEN all packages are installed, THE Installer SHALL enable SDDM systemd service for automatic startup
7. WHEN all packages are installed, THE Installer SHALL verify Hyprland can launch without errors in a test session

### Requirement 4: Hyprland Configuration with Advanced Animations and Plugins

**User Story:** As a user, I want a visually polished Hyprland configuration with macOS-hybrid aesthetics, so that I have an attractive and smooth desktop experience following Emil Kowalski's animation principles.

#### Acceptance Criteria

1. THE Compositor SHALL be configured with blur, rounded corners (radius 12px), and drop shadows on all windows
2. THE Compositor SHALL use spring-based animations (under 300ms duration) for window open, close, resize, and workspace transitions
3. THE Compositor SHALL define custom bezier curves and spring physics parameters for all motion
4. THE Installer SHALL install and configure the following plugins: Hyprglass, Hyprtrails, Hyprspace, Hyprexpo, Hyprbars, hypr-dynamic-cursors, Hyprfocus, Hyprwinwrap
5. THE Compositor SHALL define keybindings for workspace switching, window tiling, and plugin toggles
6. THE Compositor SHALL configure window rules for floating dialogs, picture-in-picture, and per-app opacity
7. IF a plugin fails to load, THEN THE Compositor SHALL log the failure and continue with remaining plugins without crashing

### Requirement 5: Theming Engine with 20 Switchable Themes

**User Story:** As a user, I want to switch between 20 desktop themes with a single command, so that I can customize my visual environment instantly.

#### Acceptance Criteria

1. THE Theme_Engine SHALL provide a Rust CLI binary that accepts a theme name and applies the theme across all desktop components
2. THE Theme_Engine SHALL support 10 community themes: WhiteSur, Colloid, Catppuccin, Nord, Dracula, Gruvbox, Tokyo Night, Rosé Pine, Everforest, Kanagawa
3. THE Theme_Engine SHALL support 10 custom Material You variants generated by Matugen from wallpaper colors
4. WHEN a theme is applied, THE Theme_Engine SHALL update colors for Waybar, terminal emulators, and Hyprland borders
5. WHEN a theme is applied, THE Theme_Engine SHALL update the wallpaper, GTK theme, icon pack, cursor theme, fonts, and notification sounds
6. THE Theme_Engine SHALL complete a full theme switch within 3 seconds on the EliteBook hardware
7. THE Theme_Engine SHALL persist the active theme selection across reboots
8. IF a theme asset is missing, THEN THE Theme_Engine SHALL fall back to the default Catppuccin theme and log a warning

### Requirement 6: Wallpaper System

**User Story:** As a user, I want animated wallpapers with smooth transitions and multiple backends, so that I have a dynamic and visually appealing desktop background.

#### Acceptance Criteria

1. THE Wallpaper_System SHALL use swww for animated transitions between static wallpapers
2. THE Wallpaper_System SHALL use mpvpaper for video wallpaper playback
3. THE Wallpaper_System SHALL use Hyprwinwrap for GLSL shader and application-as-wallpaper rendering
4. THE Wallpaper_System SHALL provide a rofi-based picker with thumbnail previews for wallpaper selection
5. THE Wallpaper_System SHALL support random wallpaper mode and timed slideshow mode
6. WHEN a wallpaper is selected, THE Wallpaper_System SHALL apply the transition within 1 second
7. THE Wallpaper_System SHALL support per-monitor wallpaper assignment in multi-display configurations

### Requirement 7: Shell, Terminal, and CLI Tools

**User Story:** As a user, I want modern terminal emulators and CLI replacements, so that I have a fast and ergonomic command-line experience.

#### Acceptance Criteria

1. THE Shell_Module SHALL install Ghostty as primary terminal, Warp as secondary terminal, and Kitty as fallback terminal
2. THE Shell_Module SHALL configure Zsh with Zinit plugin manager using lazy-loaded plugins: autosuggestions, syntax-highlighting, fzf-tab, completions
3. THE Shell_Module SHALL configure Starship prompt themed to match the active desktop theme
4. THE Shell_Module SHALL install modern CLI replacements: eza, bat, fd, ripgrep, fzf, zoxide, btop, lazygit, lazydocker, yazi, dust, procs, tldr, glow, just, mise, delta, atuin
5. THE Shell_Module SHALL configure shell aliases mapping legacy commands to modern replacements (ls→eza, cat→bat, find→fd, grep→ripgrep)
6. THE Shell_Module SHALL configure Atuin for shell history synchronization with encrypted storage
7. IF a CLI tool fails to install, THEN THE Shell_Module SHALL log the failure and continue without blocking remaining tools

### Requirement 8: Application Installation

**User Story:** As a user, I want my preferred applications installed and configured, so that I can be productive immediately after setup.

#### Acceptance Criteria

1. THE App_Module SHALL install browsers: Zen Browser, Thorium
2. THE App_Module SHALL install editors: Zed, VS Code (with Continue.dev extension), Neovim with LazyVim configuration
3. THE App_Module SHALL install productivity tools: Obsidian, Thunar file manager, Yazi terminal file manager
4. THE App_Module SHALL install media tools: mpv video player, imv image viewer, Zathura document viewer
5. THE App_Module SHALL install screenshot utility: hyprshot
6. THE Security_Layer SHALL apply Firejail profiles to Zen Browser and Thorium
7. IF an application is unavailable in repositories or AUR, THEN THE App_Module SHALL log a warning and skip the application

### Requirement 9: Developer Environment

**User Story:** As a user, I want a complete developer environment with language managers, containers, and cloud tools, so that I can develop across multiple technology stacks.

#### Acceptance Criteria

1. THE Dev_Module SHALL install mise and configure it for managing Node.js, Python, Go, Rust, and Java versions
2. THE Dev_Module SHALL install Docker, Docker Compose, and configure rootless Docker mode
3. THE Dev_Module SHALL install Podman for rootless container management
4. THE Dev_Module SHALL install Kubernetes tools: kubectl, k9s, helm
5. THE Dev_Module SHALL install infrastructure tools: Terraform, Ansible, Act (GitHub Actions local runner)
6. THE Dev_Module SHALL install cloud CLI tools: AWS CLI, Supabase CLI, PocketBase
7. THE Dev_Module SHALL configure Git with delta as the diff pager and commit signing enabled
8. THE Dev_Module SHALL generate SSH keys if none exist on the system
9. WHEN rootless Docker is configured, THE Dev_Module SHALL verify the current user can run containers without sudo

### Requirement 10: AI Harness (Sandboxed)

**User Story:** As a user, I want AI inference tools and agent frameworks installed in a sandboxed environment, so that I can use AI assistance without compromising system security.

#### Acceptance Criteria

1. THE AI_Harness SHALL configure a GPG-encrypted key store using pass for API key management
2. THE AI_Harness SHALL install bare-metal inference tools: Ollama, llm.c, llama2.c compiled for the host GPU
3. THE AI_Harness SHALL build a custom Rust-based MCP_Server for AI tool orchestration
4. THE AI_Harness SHALL install AI coding assistants on the host: Kiro CLI, Claude Code
5. THE AI_Harness SHALL install Aider inside an isolated Podman container
6. THE AI_Harness SHALL deploy agent frameworks (CrewAI, LangGraph, OpenHands) in network-restricted Podman containers
7. THE Security_Layer SHALL restrict AI agent containers to localhost-only networking by default
8. THE Security_Layer SHALL apply AppArmor and Firejail isolation to all AI agent processes
9. IF an AI tool requires Python or Node.js runtime, THEN THE AI_Harness SHALL install the tool inside a Podman container rather than on the host system

### Requirement 11: Dashboard (Ratatui TUI + Obsidian Second Brain)

**User Story:** As a user, I want an integrated system monitor and knowledge base, so that I can observe system health and manage knowledge from unified interfaces.

#### Acceptance Criteria

1. THE Ratatui_TUI SHALL display real-time system metrics: CPU thermals, memory usage, disk I/O, network throughput
2. THE Ratatui_TUI SHALL display AppArmor security event logs
3. THE Ratatui_TUI SHALL display active AI agent status and LLM inference speeds
4. WHEN the Ratatui_TUI is launched, THE Dashboard SHALL render the initial frame within 500 milliseconds
5. THE Obsidian_Vault SHALL be configured at `~/second-brain/` with PARA folder structure (Projects, Areas, Resources, Archive)
6. THE Obsidian_Vault SHALL include plugins: Homepage, Dataview, Templater, Projects, Kanban
7. THE Semantic_Daemon SHALL connect the Obsidian_Vault to a local LLM for real-time semantic note linking

### Requirement 12: Notification Center and Control Center

**User Story:** As a user, I want a macOS-style notification center and quick-settings control center, so that I can manage system settings and notifications efficiently.

#### Acceptance Criteria

1. THE Notification_Center SHALL use SwayNC with macOS-style notification cards featuring rounded corners, blur, and grouping by application
2. THE Notification_Center SHALL provide a slide-down control center panel with toggles for: WiFi, Bluetooth, brightness, volume, night light, do-not-disturb, theme switching, and power options
3. WHEN a notification arrives, THE Notification_Center SHALL display the notification card with a slide-in animation
4. THE Notification_Center SHALL support notification actions (reply, dismiss, expand) directly from the notification card
5. WHEN the control center is toggled, THE Notification_Center SHALL animate the panel open within 200 milliseconds

### Requirement 13: System Optimization for HP EliteBook 840 G1

**User Story:** As a user, I want hardware-specific optimizations for my EliteBook 840 G1, so that I get maximum performance and battery life from the aging hardware.

#### Acceptance Criteria

1. THE Optimization_Module SHALL install and configure TLP for power management with battery charge thresholds
2. THE Optimization_Module SHALL install and enable auto-cpufreq for dynamic CPU frequency scaling
3. THE Optimization_Module SHALL install and configure thermald for Intel thermal management
4. THE Optimization_Module SHALL configure zram-generator with zstd compression sized to 50% of physical RAM
5. THE Optimization_Module SHALL install ananicy-cpp for process priority management
6. THE Optimization_Module SHALL install and enable preload for application preloading based on usage patterns
7. THE Optimization_Module SHALL install irqbalance for interrupt distribution across CPU cores
8. THE Optimization_Module SHALL install earlyoom configured to trigger at 5% available memory
9. THE Optimization_Module SHALL enable Intel i915 GuC/HuC firmware loading and install intel-media-driver for VA-API hardware video decoding
10. THE Optimization_Module SHALL apply SSD optimizations: enable fstrim.timer, set noatime mount option, configure appropriate I/O scheduler

### Requirement 14: Touchscreen, Camera, and Video Calls

**User Story:** As a user, I want touchscreen gestures, on-screen keyboard, and video call support, so that I can use the EliteBook's touchscreen and camera effectively.

#### Acceptance Criteria

1. THE Touchscreen_Module SHALL install and configure Hyprgrass for multi-touch gestures (pinch-to-zoom, three-finger swipe for workspace switching)
2. THE Touchscreen_Module SHALL install wvkbd on-screen keyboard themed to match the active desktop theme
3. THE Touchscreen_Module SHALL configure wvkbd to auto-show when a text input is focused and auto-hide when a physical key is pressed
4. THE Touchscreen_Module SHALL configure v4l2-loopback and cameractrls for webcam management
5. THE Touchscreen_Module SHALL configure xdg-desktop-portal-hyprland for PipeWire-based screen sharing in video calls
6. IF the system lacks a touchscreen device, THEN THE Touchscreen_Module SHALL skip touch-related configuration and log an informational message

### Requirement 15: Multi-Display Support

**User Story:** As a user, I want smooth multi-monitor support with hot-plug detection, so that I can connect and disconnect external displays without manual configuration.

#### Acceptance Criteria

1. THE Display_Module SHALL use kanshi for declarative multi-monitor profile management
2. THE Display_Module SHALL provide pre-configured profiles: laptop-only, laptop+one-external, laptop+two-external, lid-closed-docked
3. THE Display_Module SHALL detect monitor hot-plug events and apply the matching profile within 2 seconds
4. THE Display_Module SHALL assign independent workspaces to each connected monitor based on serial number detection
5. THE Display_Module SHALL configure Waybar to appear on all active displays and respond to monitor connect/disconnect events
6. WHEN the laptop lid is closed with an external display connected, THE Display_Module SHALL disable the internal display and continue on the external display
7. WHILE running on battery power, THE Display_Module SHALL reduce external display refresh rate to conserve energy
8. THE Display_Module SHALL install nwg-displays as a GUI for manual display arrangement

### Requirement 16: Security Layer

**User Story:** As a user, I want a zero-trust security posture, so that my system is protected from compromised applications and network threats.

#### Acceptance Criteria

1. THE Security_Layer SHALL install and configure AppArmor with enforcing profiles for browsers and AI agents
2. THE Security_Layer SHALL configure Firejail sandboxing for all browser and AI agent processes
3. THE Security_Layer SHALL configure rootless Podman as the default container runtime
4. THE Security_Layer SHALL configure firewalld with a default-deny policy allowing only explicitly permitted outbound connections
5. WHEN a new AI agent container is created, THE Security_Layer SHALL apply network isolation restricting the container to localhost communication only
6. IF a sandboxed application attempts to access a restricted path, THEN THE Security_Layer SHALL deny access and log the violation

### Requirement 17: Documentation with Visuals

**User Story:** As a user, I want comprehensive documentation with architecture diagrams and visual guides, so that I can understand, maintain, and troubleshoot the system.

#### Acceptance Criteria

1. THE Installer SHALL generate a `docs/` directory containing: README, ARCHITECTURE (with Mermaid diagrams), KEYBINDINGS, THEMES gallery, AI-TOOLS reference, and TROUBLESHOOTING guide
2. THE Installer SHALL generate architecture diagrams in Mermaid format showing system component relationships
3. THE Installer SHALL generate a keybinding reference document listing all configured keyboard shortcuts
4. THE Installer SHALL generate a theme gallery document with descriptions for all 20 themes
5. THE Installer SHALL generate a troubleshooting guide with solutions for common issues

### Requirement 18: Post-Install Verification

**User Story:** As a user, I want automated verification that all components are working correctly, so that I can trust the installation is complete and functional.

#### Acceptance Criteria

1. WHEN installation completes, THE Verification_Suite SHALL execute `scripts/verify.sh` to test each installed module for basic functionality
2. THE Verification_Suite SHALL verify Hyprland launches and renders without error
3. THE Verification_Suite SHALL verify all systemd services (SDDM, PipeWire, TLP, Docker) are active and enabled
4. THE Verification_Suite SHALL verify network connectivity from within a Podman container
5. THE Verification_Suite SHALL verify the Theme_Engine can apply and revert a theme without error
6. THE Verification_Suite SHALL verify touchscreen input, notification display, and keybinding functionality
7. THE Verification_Suite SHALL output a report card in terminal with ✓/✗ pass/fail status for each component
8. THE Verification_Suite SHALL write the verification report to `~/.local/share/hypr-setup/verification-report.json`
9. IF any component fails verification, THEN THE Verification_Suite SHALL provide a remediation suggestion in the report

### Requirement 19: Language Policy Enforcement

**User Story:** As a user, I want a strict language policy that keeps the host system free of Python/Node runtime bloat, so that system performance and attack surface are minimized.

#### Acceptance Criteria

1. THE Installer SHALL enforce that no Python or Node.js packages are installed directly on the host system for runtime use
2. WHERE a tool requires Python or Node.js, THE Installer SHALL provision the tool inside a Podman container with the required runtime
3. THE Installer SHALL allow pipx for isolated Python CLI tool installation only when no compiled alternative exists
4. THE Installer SHALL document all containerized tools and their access patterns in a manifest file at `~/.local/share/hypr-setup/containerized-tools.json`
5. THE Security_Layer SHALL use AppArmor profiles to prevent containerized Python/Node processes from accessing host filesystem outside designated bind mounts

### Requirement 20: Installer Architecture and Idempotency

**User Story:** As a user, I want the installer to be a portable Bash script with idempotent execution, so that it runs on any minimal Arch installation and can safely be re-run.

#### Acceptance Criteria

1. THE Installer SHALL be implemented as a Bash script (version 5.0 or later) requiring no runtime dependencies beyond a base Arch installation
2. THE Installer SHALL be structured as modular shell scripts sourced from a `modules/` directory
3. THE Installer SHALL provide idempotent execution, allowing re-runs without duplicating work or corrupting state
4. THE Installer SHALL track completed modules in a state file at `~/.local/share/hypr-setup/state.json`
5. WHEN re-run after a partial installation, THE Installer SHALL resume from the last incomplete module

### Requirement 21: KDE Plasma 6 Fallback Desktop

**User Story:** As a user, I want a KDE Plasma 6 fallback session available, so that I have a working desktop if Hyprland encounters issues.

#### Acceptance Criteria

1. THE Installer SHALL install KDE Plasma 6 as an alternative desktop session selectable from SDDM
2. THE Installer SHALL configure KDE Plasma 6 with a theme matching the active Hyprland theme
3. WHEN Hyprland fails to start, THE Installer SHALL ensure SDDM presents the KDE Plasma fallback session as a selectable option

### Requirement 22: Claude Skills Library and Resource Bookmarks

**User Story:** As a user, I want a library of AI skill files and curated resource bookmarks, so that AI assistants have context about my system and I have quick access to tool documentation.

#### Acceptance Criteria

1. THE Installer SHALL create a skills directory at `.kiro/skills/` containing 16 or more markdown prompt files documenting system configuration, installed tools, and workflows
2. THE Installer SHALL populate the Obsidian_Vault with a resource bookmarks section linking to documentation for all installed tools
3. THE Installer SHALL generate skill files covering: system architecture, theme switching, container management, AI tool usage, and development workflows
4. THE Installer SHALL create learning path documents in the Obsidian_Vault for animation libraries, design tools, and AI frameworks
