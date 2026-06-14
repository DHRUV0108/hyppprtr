# Tech Stack

## Languages

- **Bash** — Installer scripts (install.sh, modules/, lib/)
- **Rust** — Custom tools: theme engine (hypr-theme), TUI dashboard (hypr-dash), MCP server (hypr-mcp), semantic daemon (hypr-semantic)

## Build & Test

| Tool | Purpose | Command |
|------|---------|---------|
| Cargo | Rust build system | `cargo build --release` (run inside each `rust/` subcrate) |
| bats-core | Bash test framework | `bats tests/` |
| proptest | Rust property-based testing | `cargo test` (inside Rust crates) |

### Common Commands

```bash
# Build all Rust components
for crate in rust/hypr-theme rust/hypr-dash rust/hypr-mcp rust/hypr-semantic; do
  cargo build --release --manifest-path "$crate/Cargo.toml"
done

# Run Bash tests
bats tests/

# Run Rust tests (per crate)
cargo test --manifest-path rust/hypr-theme/Cargo.toml

# Lint Bash scripts
shellcheck install.sh lib/*.sh modules/*.sh scripts/*.sh
```

## Key Libraries (Rust)

- clap — CLI argument parsing
- serde / serde_json / toml — serialization
- ratatui + crossterm — terminal UI
- tokio — async runtime
- sysinfo — system metrics
- notify — filesystem watching
- reqwest — HTTP client
- walkdir — directory traversal
- proptest — property-based testing

## Target Platform

- Arch Linux (x86_64)
- HP EliteBook 840 G1 (Intel HD 4400, 4th-gen Core i-series, touchscreen)
- Wayland (Hyprland compositor)

## Package Managers

- pacman + CachyOS repos — system packages
- yay — AUR packages
- cargo — Rust crates
- mise — language version management (Node, Python, Go, Rust, Java)

## Containerization

- Rootless Podman — default container runtime
- Docker (rootless) — secondary runtime
- All Python/Node tools run in containers, never on host
