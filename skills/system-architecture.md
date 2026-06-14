# System Architecture

Hypr-Setup is a modular Bash installer provisioning a complete Hyprland desktop environment on Arch Linux (HP EliteBook 840 G1). The system follows a pipeline architecture with 20 numbered modules executed sequentially by the master installer (`install.sh`).

## Key Components

- **Master Installer**: Orchestrates modules with CLI flags (`--skip`, `--only`), state tracking, and continue-on-failure semantics
- **State Manager**: Persists module status to `~/.local/share/hypr-setup/state.json` enabling idempotent re-runs
- **Shared Libraries**: `lib/common.sh` (logging, state, package helpers), `lib/colors.sh` (ANSI codes), `lib/hardware.sh` (detection)

## Module Execution Flow

1. Parse CLI arguments and validate module names
2. Load previous state from `state.json`
3. Display ASCII banner and execution plan
4. Execute each module sequentially (skip if already completed)
5. Log all output with ISO 8601 timestamps to `~/.local/share/hypr-setup/install.log`
6. Display summary report (succeeded/failed/skipped)

## Design Constraints

- **Language Policy**: Only C/C++/Rust/Zig on host; Python/Node exclusively in containers
- **Zero-Trust Security**: AppArmor + Firejail + rootless Podman + default-deny firewalld
- **Idempotency**: Re-runs skip completed modules via state tracking
- **Continue-on-Failure**: Individual package failures never abort a module

## Custom Rust Components

| Component | Binary | Purpose |
|-----------|--------|---------|
| Theme Engine | `hypr-theme` | 20-theme switching across all desktop components |
| Dashboard TUI | `hypr-dash` | Real-time system monitor (Ratatui) |
| MCP Server | `hypr-mcp` | AI tool orchestration via Model Context Protocol |
| Semantic Daemon | `hypr-semantic` | Obsidian vault semantic linking via local LLM |

## Configuration Locations

- Installer state: `~/.local/share/hypr-setup/state.json`
- Installer log: `~/.local/share/hypr-setup/install.log`
- Theme config: `~/.config/hypr-setup/theme.toml`
- Hyprland config: `~/.config/hypr/`
- Theme definitions: `/usr/share/hypr-setup/themes/`

## Troubleshooting

- Check `~/.local/share/hypr-setup/install.log` for timestamped error details
- Use `state.json` to identify which modules failed and re-run the installer
- Run `scripts/verify.sh` for post-install component health checks
