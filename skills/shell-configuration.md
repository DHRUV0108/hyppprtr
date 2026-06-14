# Shell Configuration

Hypr-Setup provisions a modern Zsh shell environment with Zinit plugin management, Starship prompt, Atuin history sync, and CLI replacements for legacy tools.

## Shell Stack

- **Shell**: Zsh (default login shell)
- **Plugin Manager**: Zinit (turbo-mode deferred loading)
- **Prompt**: Starship (theme-aware palette from Theme Engine)
- **History**: Atuin (encrypted local sync, fuzzy search)

## Zinit Plugins

Loaded with turbo-mode for fast shell startup:
- `zsh-autosuggestions` — inline suggestions from history
- `zsh-syntax-highlighting` — real-time command colorization
- `fzf-tab` — fuzzy completion menu
- `zsh-completions` — additional completion definitions

## Terminal Emulators

| Terminal | Role | Launch Key |
|----------|------|-----------|
| Ghostty | Primary | `SUPER + Return` |
| Warp | Secondary (AI features) | `SUPER + Shift + Return` |
| Kitty | Fallback | `SUPER + Alt + Return` |

All terminals have color schemes managed by the Theme Engine and update on theme switch.

## Key CLI Tools

```bash
eza --icons --git              # ls replacement with git info
bat --style=numbers            # cat with syntax highlighting
fd -e rs                       # find Rust files
rg "pattern" --type rust       # grep in Rust files only
zoxide query projects          # smart directory jumping
fzf --preview 'bat {}'         # fuzzy file finder with preview
btop                           # system monitor
lazygit                        # TUI git client
lazydocker                     # TUI Docker manager
yazi                           # terminal file manager
dust                           # visual disk usage
procs --tree                   # process tree
tldr git commit                # simplified man pages
glow README.md                 # render markdown in terminal
just build                     # command runner (like make)
delta                          # syntax-highlighted diffs
```

## Configuration Files

- Zsh config: `~/.config/hypr/shell/.zshrc` (deployed from `config/shell/.zshrc`)
- Starship: `~/.config/starship.toml`
- Aliases: `~/.config/hypr/shell/aliases.zsh`
- Atuin: `~/.config/atuin/config.toml` (encryption enabled)

## Atuin Shell History

```bash
# Fuzzy search history
Ctrl+R                         # Opens Atuin interactive search

# Search by command
atuin search "docker"

# Statistics
atuin stats
```

## Troubleshooting

- Slow shell startup: check `zsh -i -c exit` timing, disable turbo plugins one by one
- Autosuggestions not appearing: verify `zsh-autosuggestions` loaded with `zinit list`
- Starship wrong colors: run `hypr-theme apply <current-theme>` to regenerate palette
- Atuin not recording: verify daemon with `atuin status`
- Completions missing: run `zinit creinstall zsh-completions`
