# Product: Hypr-Setup

Hypr-Setup is a bare-metal Hyprland desktop environment installer for Arch Linux, targeting the HP EliteBook 840 G1. It provisions a complete AI-augmented development command center from a minimal Arch base install.

## Key Capabilities

- CachyOS kernel with BORE scheduler
- Hyprland compositor with macOS-hybrid aesthetics
- 20-theme switching engine (10 community + 10 Material You)
- Developer tooling (containers, language managers, cloud CLIs)
- Bare-metal AI inference with sandboxed agent frameworks
- Multi-display hot-plug support and touchscreen integration
- Zero-trust security posture (AppArmor, Firejail, rootless Podman, default-deny firewall)
- Ratatui system monitor TUI and Obsidian second-brain knowledge base

## Design Principles

- Modular installer: each subsystem is an independent module that can be skipped or run solo
- Continue-on-failure: individual package failures never abort a module
- Idempotent: re-running skips already-completed modules via state tracking
- Strict language policy: C/C++/Rust/Zig on host; Python/Node only in containers
