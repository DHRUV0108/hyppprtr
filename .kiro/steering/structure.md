# Project Structure

```
hypr-setup/
├── install.sh              # Entry point — orchestrates all modules
├── lib/                    # Shared Bash libraries
│   ├── colors.sh           # ANSI color codes
│   ├── common.sh           # Logging, state management, package helpers
│   └── hardware.sh         # Hardware detection utilities
├── modules/                # Installer modules (numbered for execution order)
│   ├── 01-preflight.sh
│   ├── 02-kernel.sh
│   ├── 03-base-packages.sh
│   ├── 04-hyprland-config.sh
│   ├── 05-theme-engine.sh
│   ├── 06-wallpaper.sh
│   ├── 07-shell.sh
│   ├── 08-apps.sh
│   ├── 09-dev.sh
│   ├── 10-ai-harness.sh
│   ├── 11-dashboard.sh
│   ├── 12-notifications.sh
│   ├── 13-optimization.sh
│   ├── 14-touchscreen.sh
│   ├── 15-display.sh
│   ├── 16-security.sh
│   ├── 17-docs.sh
│   ├── 18-kde-fallback.sh
│   ├── 19-skills.sh
│   └── 20-verify.sh
├── rust/                   # Custom Rust components
│   ├── hypr-theme/         # Theme switching CLI
│   ├── hypr-dash/          # Ratatui system monitor TUI
│   ├── hypr-mcp/           # MCP server for AI orchestration
│   └── hypr-semantic/      # Obsidian semantic linking daemon
├── config/                 # Dotfile templates deployed by modules
│   ├── hyprland/           # Compositor config (animations, keybinds, plugins, window rules)
│   ├── shell/              # .zshrc, starship.toml, aliases.zsh
│   ├── swaync/             # Notification center config + CSS
│   ├── kanshi/             # Multi-monitor profiles
│   ├── waybar/             # Bar config + style
│   ├── terminals/          # Ghostty, Warp, Kitty configs
│   └── security/           # AppArmor profiles, Firejail profiles, firewalld rules
├── themes/                 # 20 theme definitions (TOML)
│   ├── catppuccin/
│   ├── nord/
│   ├── ...
│   └── material-you-10/
├── assets/                 # Static assets (banner.txt, wallpapers)
├── containers/             # Containerfiles for sandboxed AI tools
│   ├── aider/
│   ├── crewai/
│   ├── langgraph/
│   └── openhands/
├── scripts/                # Standalone utility scripts (verify.sh)
├── skills/                 # Kiro skill markdown files
├── docs/                   # Generated documentation
└── tests/                  # bats test files
```

## Conventions

- Modules are prefixed with two-digit numbers for execution ordering
- Each module is self-contained and sources `lib/common.sh` for shared utilities
- State is tracked in `~/.local/share/hypr-setup/state.json`
- Logs write to `~/.local/share/hypr-setup/install.log`
- Config files use template placeholders (e.g., `{{theme_color}}`) that the theme engine fills
- Rust crates each have their own `Cargo.toml` (no workspace manifest)
