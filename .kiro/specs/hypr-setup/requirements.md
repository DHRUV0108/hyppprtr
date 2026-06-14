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
2. THE Installer SHALL provide `--skip <module>` and `--only <module>` flags to selectively include or exclude installation modules, where multiple flags may be passed in a single invocation
3. IF both `--skip` and `--only` flags are provided in the same invocation, THEN THE Installer SHALL exit without executing any modules and display an error message indicating that the two flags are mutually exclusive
4. THE Installer SHALL write all installation output to `~/.local/share/hypr-setup/install.log` with ISO 8601 timestamps, creating the parent directory if it does not exist
5. THE Installer SHALL provide color-coded terminal output (info, success, warning, error) using ANSI escape codes
6. THE Installer SHALL display an ASCII art banner and an installation plan summary listing the modules that will be executed, in order, before beginning work
7. THE Installer SHALL detect the current system state (CPU architecture, GPU model, available disk space, hardware model) before beginning installation
8. IF available disk space is less than 2 GB, THEN THE Installer SHALL display a warning indicating insufficient disk space and prompt the user for confirmation before proceeding
9. IF a module exits with a non-zero exit code, THEN THE Installer SHALL log the error with the module name and exit code, mark the module as failed, and continue with remaining modules
10. IF a `--skip` or `--only` flag references a module name that does not exist in the module list, THEN THE Installer SHALL exit without executing any modules and display an error message listing the invalid module name(s)
11. WHEN all modules have been executed or skipped, THE Installer SHALL display a summary report listing the count and names of succeeded, skipped, and failed modules

### Requirement 2: Preflight Checks and CachyOS Kernel Installation

**User Story:** As a user, I want the installer to validate my system and install an optimized kernel, so that I have a stable foundation before desktop provisioning.

#### Acceptance Criteria

1. WHEN the Installer starts, THE Preflight_Module SHALL verify the system is running Arch Linux by confirming pacman executes a package query successfully (exit code 0)
2. WHEN the Installer starts, THE Preflight_Module SHALL verify active network connectivity by reaching archlinux.org with a maximum timeout of 10 seconds
3. WHEN the Installer starts, THE Preflight_Module SHALL verify at least 50GB of free disk space on the root filesystem partition
4. IF the Preflight_Module detects existing Hyprland-related configuration directories (`~/.config/hypr/`, `~/.config/waybar/`, `~/.config/swaync/`), THEN THE Preflight_Module SHALL create a timestamped backup in `~/.config/hypr-setup-backup/`
5. IF any preflight check fails, THEN THE Preflight_Module SHALL log the specific failure reason to the installation log, display an error message in the terminal identifying the failed check, and abort the installation
6. WHEN preflight checks pass, THE Kernel_Module SHALL add the CachyOS repositories to pacman configuration
7. WHEN repositories are configured, THE Kernel_Module SHALL install the linux-cachyos kernel with BORE scheduler
8. WHEN the kernel is installed, THE Kernel_Module SHALL install cachyos-settings for sysctl tuning
9. WHEN the kernel is installed, THE Kernel_Module SHALL update the bootloader configuration (GRUB or systemd-boot) to include the new kernel entry
10. IF the system uses a bootloader other than GRUB or systemd-boot, THEN THE Kernel_Module SHALL log the incompatibility to the installation log, display a warning message in the terminal, and skip kernel installation
11. IF the kernel package installation fails, THEN THE Kernel_Module SHALL log the failure reason, preserve the existing kernel configuration unchanged, and report the failure to the Installer

### Requirement 3: Base System Packages and Hyprland Core

**User Story:** As a user, I want Hyprland and essential Wayland components installed, so that I have a functional compositor and display manager.

#### Acceptance Criteria

1. THE Package_Manager SHALL install Hyprland compositor and the following Wayland protocol libraries: xdg-desktop-portal-hyprland, qt5-wayland, qt6-wayland
2. THE Package_Manager SHALL install polkit-kde-agent for privilege escalation prompts
3. THE Package_Manager SHALL install SDDM display manager with a macOS-style theme (sddm-theme-sugar-candy or equivalent community theme featuring rounded input fields, blurred background, and centered login form)
4. THE Package_Manager SHALL install PipeWire, WirePlumber, and PipeWire-Pulse for audio management
5. THE Package_Manager SHALL install core desktop utilities: brightnessctl, playerctl, wl-clipboard, grim, slurp, swappy
6. WHEN all packages are installed, THE Installer SHALL enable the sddm.service systemd unit for automatic startup at boot
7. WHEN all packages are installed, THE Installer SHALL verify Hyprland can launch a headless or nested session and exit cleanly with a zero exit code within 10 seconds
8. IF a package fails to install, THEN THE Package_Manager SHALL log the package name and error, and continue installing remaining packages without aborting the module

### Requirement 4: Hyprland Configuration with Advanced Animations and Plugins

**User Story:** As a user, I want a visually polished Hyprland configuration with macOS-hybrid aesthetics, so that I have an attractive and smooth desktop experience following Emil Kowalski's animation principles.

#### Acceptance Criteria

1. THE Compositor SHALL be configured with blur (8 passes, strength 6), rounded corners (radius 12px), and drop shadows (range 12, offset 3x3, color rgba(0,0,0,0.4)) on all windows
2. THE Compositor SHALL use spring-based animations with duration under 300ms for window open, close, resize, and workspace transitions
3. THE Compositor SHALL define at least 3 custom bezier curves for motion easing applied to window animations and workspace transitions
4. THE Installer SHALL install the following plugins via hyprpm and verify each plugin loads without error: Hyprglass, Hyprtrails, Hyprspace, Hyprexpo, Hyprbars, hypr-dynamic-cursors, Hyprfocus, Hyprwinwrap
5. THE Compositor SHALL define keybindings using SUPER as the primary modifier for 10 workspaces, directional window tiling (left, right, up, down), and toggle keybindings for each installed plugin
6. THE Compositor SHALL configure window rules matching by window class for: floating dialogs (class matching dialog or popup), picture-in-picture (pinned, 20% screen width, bottom-right corner), and per-app opacity (inactive window opacity 0.85)
7. IF a plugin fails to load, THEN THE Compositor SHALL log the plugin name and failure reason to the Hyprland log and continue operating with remaining plugins without crashing

### Requirement 5: Theming Engine with 20 Switchable Themes

**User Story:** As a user, I want to switch between 20 desktop themes with a single command, so that I can customize my visual environment instantly.

#### Acceptance Criteria

1. THE Theme_Engine SHALL provide a Rust CLI binary that accepts a theme name as a positional argument and applies the theme across all desktop components
2. THE Theme_Engine SHALL support 10 community themes: WhiteSur, Colloid, Catppuccin, Nord, Dracula, Gruvbox, Tokyo Night, Rosé Pine, Everforest, Kanagawa
3. THE Theme_Engine SHALL support 10 custom Material You variants pre-generated by Matugen from the wallpapers bundled with the installer, and regenerate variants when the user supplies a new wallpaper to Matugen
4. WHEN a theme is applied, THE Theme_Engine SHALL update colors for Waybar, Ghostty, Warp, Kitty, and Hyprland borders
5. WHEN a theme is applied, THE Theme_Engine SHALL update the wallpaper, GTK theme, icon pack, cursor theme, fonts, and notification sounds
6. THE Theme_Engine SHALL complete a full theme switch within 3 seconds on the EliteBook hardware
7. THE Theme_Engine SHALL persist the active theme selection to a configuration file and restore the selected theme on login
8. IF the user provides a theme name that does not match any of the 20 available themes, THEN THE Theme_Engine SHALL exit with a non-zero exit code and print an error message indicating the invalid name along with the list of valid theme names
9. IF a theme asset is missing during application, THEN THE Theme_Engine SHALL fall back to the default Catppuccin theme, print a warning to stderr, and log the warning to `~/.local/share/hypr-setup/theme-engine.log`
10. WHEN a theme is successfully applied, THE Theme_Engine SHALL exit with exit code 0 and print a confirmation message indicating the active theme name

### Requirement 6: Wallpaper System

**User Story:** As a user, I want animated wallpapers with smooth transitions and multiple backends, so that I have a dynamic and visually appealing desktop background.

#### Acceptance Criteria

1. THE Wallpaper_System SHALL use swww for animated transitions between static wallpapers
2. THE Wallpaper_System SHALL use mpvpaper for video wallpaper playback
3. THE Wallpaper_System SHALL use Hyprwinwrap for GLSL shader and application-as-wallpaper rendering
4. THE Wallpaper_System SHALL provide a rofi-based picker with thumbnail previews (maximum 256x256 pixels) that displays wallpapers from the `~/Pictures/wallpapers/` directory
5. THE Wallpaper_System SHALL support random wallpaper mode and timed slideshow mode with a configurable interval (default 15 minutes, minimum 1 minute)
6. WHEN a wallpaper is selected, THE Wallpaper_System SHALL apply the transition within 1 second
7. THE Wallpaper_System SHALL support per-monitor wallpaper assignment in multi-display configurations, with only one backend active per monitor at a time
8. IF a wallpaper backend (swww, mpvpaper, or Hyprwinwrap) is not installed or fails to start, THEN THE Wallpaper_System SHALL fall back to swww for static wallpaper display and log a warning
9. WHEN the user switches between wallpaper types (static, video, shader), THE Wallpaper_System SHALL terminate the previously active backend on that monitor before starting the new backend

### Requirement 7: Shell, Terminal, and CLI Tools

**User Story:** As a user, I want modern terminal emulators and CLI replacements, so that I have a fast and ergonomic command-line experience.

#### Acceptance Criteria

1. THE Shell_Module SHALL install Ghostty as the default terminal bound to the primary launch keybinding, Warp as a secondary terminal available via an alternate keybinding, and Kitty as a fallback terminal used if Ghostty is unavailable
2. THE Shell_Module SHALL set Zsh as the default login shell and configure it with Zinit plugin manager using turbo-mode deferred loading for plugins: autosuggestions, syntax-highlighting, fzf-tab, completions
3. THE Shell_Module SHALL configure Starship prompt with a palette sourced from the active desktop theme colors managed by the Theme_Engine
4. THE Shell_Module SHALL install modern CLI replacements: eza, bat, fd, ripgrep, fzf, zoxide, btop, lazygit, lazydocker, yazi, dust, procs, tldr, glow, just, mise, delta, atuin
5. THE Shell_Module SHALL configure shell aliases mapping legacy commands to modern replacements: ls→eza, cat→bat, find→fd, grep→ripgrep, du→dust, ps→procs, top→btop, diff→delta
6. THE Shell_Module SHALL configure Atuin for shell history synchronization with local encryption enabled in the Atuin configuration
7. IF a CLI tool fails to install, THEN THE Shell_Module SHALL log the tool name and failure reason to the installer log file and continue installing remaining tools
8. WHEN the Theme_Engine applies a new theme, THE Shell_Module SHALL update the Starship configuration and terminal emulator color schemes to reflect the new theme palette

### Requirement 8: Application Installation

**User Story:** As a user, I want my preferred applications installed and configured, so that I can be productive immediately after setup.

#### Acceptance Criteria

1. THE App_Module SHALL install browsers: Zen Browser, Thorium
2. THE App_Module SHALL install editors: Zed, VS Code (with Continue.dev extension verified installed via `code --list-extensions`), Neovim with LazyVim configuration
3. THE App_Module SHALL install productivity tools: Obsidian, Thunar file manager, Yazi terminal file manager
4. THE App_Module SHALL install media tools: mpv video player, imv image viewer, Zathura document viewer
5. THE App_Module SHALL install screenshot utility: hyprshot
6. THE Security_Layer SHALL apply Firejail profiles to Zen Browser and Thorium restricting filesystem access to `~/Downloads` and `~/.config/<browser>` and blocking direct network access to private IP ranges
7. IF an application is unavailable in repositories or AUR, THEN THE App_Module SHALL log a warning and skip the application
8. WHEN all applications are installed, THE App_Module SHALL verify each application binary is on PATH and launches without immediate crash (exit code 0 or displays a window within 5 seconds)

### Requirement 9: Developer Environment

**User Story:** As a user, I want a complete developer environment with language managers, containers, and cloud tools, so that I can develop across multiple technology stacks.

#### Acceptance Criteria

1. THE Dev_Module SHALL install mise and configure it with plugins for managing Node.js, Python, Go, Rust, and Java versions, with each plugin activated in the user's shell configuration
2. THE Dev_Module SHALL install Docker, Docker Compose, and configure rootless Docker mode for the current user
3. THE Dev_Module SHALL install Podman for rootless container management
4. THE Dev_Module SHALL install Kubernetes tools: kubectl, k9s, helm
5. THE Dev_Module SHALL install infrastructure tools: Terraform, Ansible, Act (GitHub Actions local runner)
6. THE Dev_Module SHALL install cloud CLI tools: AWS CLI, Supabase CLI, PocketBase
7. THE Dev_Module SHALL configure Git with delta as the diff pager and GPG-based commit signing enabled using the user's existing GPG key
8. IF no SSH key exists in `~/.ssh/`, THEN THE Dev_Module SHALL generate an ed25519 SSH key pair without a passphrase prompt (empty passphrase)
9. WHEN rootless Docker is configured, THE Dev_Module SHALL verify the current user can run containers without sudo by executing a test container
10. IF a developer tool fails to install, THEN THE Dev_Module SHALL log the failure and continue installing remaining tools without aborting the module
11. IF rootless Docker verification fails, THEN THE Dev_Module SHALL log the error with a remediation hint and mark Docker as degraded in the module status report

### Requirement 10: AI Harness (Sandboxed)

**User Story:** As a user, I want AI inference tools and agent frameworks installed in a sandboxed environment, so that I can use AI assistance without compromising system security.

#### Acceptance Criteria

1. THE AI_Harness SHALL configure a GPG-encrypted key store using pass for API key management
2. THE AI_Harness SHALL install bare-metal inference tools: Ollama, llm.c, llama2.c compiled for the host GPU
3. THE AI_Harness SHALL build a custom Rust-based MCP_Server for AI tool orchestration
4. THE AI_Harness SHALL install AI coding assistants on the host: Kiro CLI, Claude Code
5. THE AI_Harness SHALL install Aider inside a Podman container with network restricted to localhost-only and filesystem access limited to explicitly bound project directories
6. THE AI_Harness SHALL deploy agent frameworks (CrewAI, LangGraph, OpenHands) in network-restricted Podman containers with read-write bind mounts to designated workspace directories for source code access
7. THE Security_Layer SHALL restrict AI agent containers to localhost-only networking by default
8. THE Security_Layer SHALL apply AppArmor and Firejail isolation to host-installed AI tools (Kiro CLI, Claude Code) and AppArmor confinement to all AI agent containers
9. IF an AI tool requires Python or Node.js runtime, THEN THE AI_Harness SHALL install the tool inside a Podman container rather than on the host system
10. THE AI_Harness SHALL configure containerized AI tools to access the host pass store for API key retrieval via a read-only bind mount of the encrypted store
11. WHEN all AI tools are installed, THE AI_Harness SHALL execute a smoke test for each tool verifying process startup and exit code 0 within 30 seconds

### Requirement 11: Dashboard (Ratatui TUI + Obsidian Second Brain)

**User Story:** As a user, I want an integrated system monitor and knowledge base, so that I can observe system health and manage knowledge from unified interfaces.

#### Acceptance Criteria

1. THE Ratatui_TUI SHALL display system metrics (CPU thermals, memory usage, disk I/O, network throughput) refreshed every 1 second
2. THE Ratatui_TUI SHALL display the most recent 100 AppArmor security event log entries, ordered newest-first
3. THE Ratatui_TUI SHALL display the status (running or stopped) of each AI agent container and LLM inference speed in tokens per second, refreshed every 2 seconds
4. WHEN the Ratatui_TUI is launched, THE Dashboard SHALL render the initial frame within 500 milliseconds
5. THE Obsidian_Vault SHALL be configured at `~/second-brain/` with PARA folder structure (Projects, Areas, Resources, Archive)
6. THE Obsidian_Vault SHALL include plugins: Homepage, Dataview, Templater, Projects, Kanban
7. WHEN a note is saved in the Obsidian_Vault, THE Semantic_Daemon SHALL generate bidirectional links to related notes within 5 seconds, based on semantic similarity computed by the local LLM
8. IF a monitored data source (AppArmor logs, AI agent containers, or system metrics) is unavailable, THEN THE Ratatui_TUI SHALL display a status indicator showing the source as unreachable and continue displaying available data
9. IF the local LLM is not running, THEN THE Semantic_Daemon SHALL log a warning and retry connection every 30 seconds until the LLM becomes available, without blocking Obsidian_Vault usage

### Requirement 12: Notification Center and Control Center

**User Story:** As a user, I want a macOS-style notification center and quick-settings control center, so that I can manage system settings and notifications efficiently.

#### Acceptance Criteria

1. THE Notification_Center SHALL use SwayNC with notification cards featuring rounded corners (12px radius), background blur, and grouping by application, styled to match the active Theme_Engine theme
2. THE Notification_Center SHALL provide a slide-down control center panel with toggles for: WiFi, Bluetooth, brightness, volume, night light, do-not-disturb, theme switching, and power options (lock, suspend, reboot, shutdown)
3. WHEN a notification arrives, THE Notification_Center SHALL display the notification card with a slide-in animation completing within 300 milliseconds, and the card SHALL remain visible for 5 seconds before auto-dismissing
4. THE Notification_Center SHALL support notification actions (reply, dismiss, expand) directly from the notification card
5. WHEN the control center is toggled, THE Notification_Center SHALL animate the panel open within 200 milliseconds
6. WHILE do-not-disturb mode is active, THE Notification_Center SHALL suppress all visual and audible notification alerts and queue incoming notifications for display in the notification history when do-not-disturb is deactivated
7. WHEN the control center is opened, THE Notification_Center SHALL display a scrollable notification history containing notifications received within the last 24 hours, up to a maximum of 100 entries

### Requirement 13: System Optimization for HP EliteBook 840 G1

**User Story:** As a user, I want hardware-specific optimizations for my EliteBook 840 G1, so that I get maximum performance and battery life from the aging hardware.

#### Acceptance Criteria

1. THE Optimization_Module SHALL install and configure TLP for power management with battery charge thresholds set to start charging at 75% and stop charging at 80%
2. THE Optimization_Module SHALL install and enable auto-cpufreq for dynamic CPU frequency scaling, configured to defer CPU governor management to TLP to avoid conflict
3. THE Optimization_Module SHALL install and configure thermald for Intel thermal management
4. THE Optimization_Module SHALL configure zram-generator with zstd compression sized to 50% of physical RAM
5. THE Optimization_Module SHALL install ananicy-cpp for process priority management
6. THE Optimization_Module SHALL install and enable preload for application preloading based on usage patterns
7. THE Optimization_Module SHALL install irqbalance for interrupt distribution across CPU cores
8. THE Optimization_Module SHALL install earlyoom configured to trigger at 5% available memory and 5% available swap
9. THE Optimization_Module SHALL enable Intel i915 GuC/HuC firmware loading and install intel-media-driver for VA-API hardware video decoding
10. THE Optimization_Module SHALL apply SSD optimizations: enable fstrim.timer on a weekly schedule, set noatime mount option, and configure the mq-deadline I/O scheduler
11. WHEN all optimization tools are installed, THE Optimization_Module SHALL verify that all associated systemd services (tlp, auto-cpufreq, thermald, earlyoom, irqbalance, preload, fstrim.timer) are enabled and active
12. IF an optimization package fails to install, THEN THE Optimization_Module SHALL log the failure, skip the failed tool, and continue installing remaining optimization tools

### Requirement 14: Touchscreen, Camera, and Video Calls

**User Story:** As a user, I want touchscreen gestures, on-screen keyboard, and video call support, so that I can use the EliteBook's touchscreen and camera effectively.

#### Acceptance Criteria

1. THE Touchscreen_Module SHALL install and configure Hyprgrass for multi-touch gestures (pinch-to-zoom, three-finger swipe for workspace switching)
2. THE Touchscreen_Module SHALL install wvkbd on-screen keyboard themed to match the active desktop theme
3. WHEN a text input field receives focus, THE Touchscreen_Module SHALL display the wvkbd on-screen keyboard within 500 milliseconds, and WHEN a physical key is pressed, THE Touchscreen_Module SHALL hide the on-screen keyboard within 300 milliseconds
4. THE Touchscreen_Module SHALL configure v4l2-loopback for virtual camera device creation and cameractrls for webcam parameter adjustment (brightness, contrast, white balance)
5. THE Touchscreen_Module SHALL configure xdg-desktop-portal-hyprland for PipeWire-based screen sharing in video calls
6. IF the system lacks a touchscreen device, THEN THE Touchscreen_Module SHALL skip Hyprgrass and wvkbd configuration and log an informational message
7. IF the system lacks a camera device, THEN THE Touchscreen_Module SHALL skip v4l2-loopback and cameractrls configuration and log an informational message

### Requirement 15: Multi-Display Support

**User Story:** As a user, I want smooth multi-monitor support with hot-plug detection, so that I can connect and disconnect external displays without manual configuration.

#### Acceptance Criteria

1. THE Display_Module SHALL use kanshi for declarative multi-monitor profile management
2. THE Display_Module SHALL provide pre-configured profiles: laptop-only, laptop+one-external, laptop+two-external, lid-closed-docked
3. WHEN a monitor hot-plug event is detected, THE Display_Module SHALL apply the matching kanshi profile within 2 seconds
4. WHEN a monitor is connected and its serial number is recognized, THE Display_Module SHALL assign a dedicated set of workspaces (minimum 5 per monitor) to that display
5. IF a connected monitor's serial number is not recognized or cannot be read, THEN THE Display_Module SHALL apply a default workspace assignment (minimum 5 workspaces) and use the kanshi fallback profile
6. THE Display_Module SHALL configure Waybar to appear on all active displays and update its instances within 2 seconds of a monitor connect or disconnect event
7. WHEN the laptop lid is closed with an external display connected, THE Display_Module SHALL disable the internal display and continue on the external display
8. WHILE running on battery power, THE Display_Module SHALL reduce external display refresh rate to 60 Hz or lower to conserve energy
9. IF a monitor hot-plug event occurs and no kanshi profile matches the current display combination, THEN THE Display_Module SHALL apply a mirrored-display fallback configuration and log the unmatched combination
10. THE Display_Module SHALL install nwg-displays as a GUI for manual display arrangement

### Requirement 16: Security Layer

**User Story:** As a user, I want a zero-trust security posture, so that my system is protected from compromised applications and network threats.

#### Acceptance Criteria

1. THE Security_Layer SHALL install and configure AppArmor with enforcing profiles for browsers and AI agents, and add `apparmor=1 security=apparmor` to kernel boot parameters
2. THE Security_Layer SHALL configure Firejail sandboxing for all browser and AI agent processes
3. THE Security_Layer SHALL configure rootless Podman as the default container runtime
4. THE Security_Layer SHALL configure firewalld with a default-deny policy allowing only DNS (port 53), HTTP (port 80), HTTPS (port 443), and SSH (port 22) outbound connections
5. WHEN a new AI agent container is created, THE Security_Layer SHALL apply network isolation restricting the container to localhost communication only
6. IF a sandboxed application attempts to access a restricted path outside its designated profile directories, THEN THE Security_Layer SHALL deny access and log the violation to `/var/log/apparmor/violations.log`
7. WHEN all security components are installed, THE Security_Layer SHALL verify AppArmor profiles are loaded in enforcing mode and firewalld is active with the configured policy

### Requirement 17: Documentation with Visuals

**User Story:** As a user, I want comprehensive documentation with architecture diagrams and visual guides, so that I can understand, maintain, and troubleshoot the system.

#### Acceptance Criteria

1. THE Installer SHALL generate a `docs/` directory at the project root containing markdown files: README.md, ARCHITECTURE.md (with Mermaid diagrams), KEYBINDINGS.md, THEMES.md, AI-TOOLS.md, and TROUBLESHOOTING.md
2. THE Installer SHALL generate architecture diagrams in Mermaid format within ARCHITECTURE.md showing relationships between all installer modules (Preflight_Module, Kernel_Module, Shell_Module, App_Module, Dev_Module, AI_Harness, Theme_Engine, Display_Module, Security_Layer, Optimization_Module, Touchscreen_Module, Verification_Suite)
3. THE Installer SHALL generate a keybinding reference document listing all keyboard shortcuts configured by the Compositor, plugins, and Waybar, organized by category (workspace, window management, application launch, plugin toggles)
4. THE Installer SHALL generate a theme gallery document listing all 20 themes with each entry containing: theme name, color palette summary, source (community or Material You), and compatible wallpaper backend
5. THE Installer SHALL generate a troubleshooting guide containing at least 10 problem/solution entries covering: Hyprland launch failures, theme switching errors, display hot-plug issues, audio problems, container networking, AI tool failures, touchscreen detection, kernel boot issues, service activation failures, and permission errors
6. IF the Installer fails to generate any documentation file, THEN THE Installer SHALL log the failure and continue installation without blocking remaining modules

### Requirement 18: Post-Install Verification

**User Story:** As a user, I want automated verification that all components are working correctly, so that I can trust the installation is complete and functional.

#### Acceptance Criteria

1. WHEN installation completes, THE Verification_Suite SHALL read the installer state file (`~/.local/share/hypr-setup/state.json`) to determine which modules were installed, and execute `scripts/verify.sh` to test only those modules
2. THE Verification_Suite SHALL verify Hyprland launches and exits with code 0 within 10 seconds when started in a headless validation mode
3. THE Verification_Suite SHALL verify all systemd services (SDDM, PipeWire, TLP, Docker) are reported as active and enabled via systemctl
4. THE Verification_Suite SHALL verify network connectivity from within a Podman container by performing DNS resolution and an HTTP GET request to a known endpoint, succeeding if a 2xx response is received within 10 seconds
5. THE Verification_Suite SHALL verify the Theme_Engine can apply and revert a theme, succeeding if both operations exit with code 0 within 3 seconds each
6. IF the system has a touchscreen device node present, THEN THE Verification_Suite SHALL verify the touchscreen input device is recognized, the SwayNC notification daemon is running, and the Hyprland keybinding configuration parses without syntax errors
7. IF a hardware-dependent component (touchscreen, external display) is not detected, THEN THE Verification_Suite SHALL mark that check as skipped rather than failed
8. THE Verification_Suite SHALL output a report card in terminal with ✓/✗/⊘ (pass/fail/skipped) status for each component
9. THE Verification_Suite SHALL write the verification report to `~/.local/share/hypr-setup/verification-report.json`
10. IF any component fails verification, THEN THE Verification_Suite SHALL include a remediation suggestion for each failed component in the report
11. IF any individual verification check does not complete within 30 seconds, THEN THE Verification_Suite SHALL terminate that check, mark it as failed with a timeout indication, and proceed to the next check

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

1. THE Installer SHALL install the KDE Plasma 6 desktop environment and register a Plasma session entry selectable from the SDDM session menu
2. WHEN the Theme_Engine applies a theme, THE Theme_Engine SHALL synchronize the KDE Plasma color scheme, wallpaper, icon pack, and cursor theme to match the applied Hyprland theme
3. THE Installer SHALL configure SDDM to list all installed session types, ensuring the KDE Plasma session remains selectable regardless of Hyprland session availability
4. IF the KDE Plasma theme synchronization fails for any property, THEN THE Theme_Engine SHALL retain the previous KDE theme settings and log a warning

### Requirement 22: Claude Skills Library and Resource Bookmarks

**User Story:** As a user, I want a library of AI skill files and curated resource bookmarks, so that AI assistants have context about my system and I have quick access to tool documentation.

#### Acceptance Criteria

1. THE Installer SHALL create a skills directory at `.kiro/skills/` containing 16 or more markdown prompt files, each at least 200 characters in length, documenting system configuration, installed tools, and workflows
2. THE Installer SHALL populate the Obsidian_Vault Resources folder with a resource bookmarks note containing a categorized list of documentation links (one link per installed tool) organized by module (Shell, Dev, AI, Apps)
3. THE Installer SHALL generate skill files covering: system architecture, theme switching, container management, AI tool usage, and development workflows, with at least one dedicated skill file per topic area
4. THE Installer SHALL create learning path documents in the Obsidian_Vault Resources folder for animation libraries, design tools, and AI frameworks, each containing: an overview section, a sequenced list of topics, and links to relevant documentation
5. IF a skill file or bookmark document cannot be generated due to missing tool information, THEN THE Installer SHALL log the skipped item and continue generating remaining files without interruption
