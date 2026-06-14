# Keybindings

Hypr-Setup configures comprehensive keyboard shortcuts using SUPER as the primary modifier, covering workspace navigation, window management, application launching, and plugin toggles.

## Workspace Navigation

| Key | Action |
|-----|--------|
| `SUPER + 1-0` | Switch to workspace 1-10 |
| `SUPER + Shift + 1-0` | Move active window to workspace 1-10 |
| `SUPER + Mouse Scroll` | Cycle through workspaces |
| `SUPER + Tab` | Workspace overview (Hyprspace) |
| `SUPER + E` | Workspace grid (Hyprexpo) |

## Window Management

| Key | Action |
|-----|--------|
| `SUPER + Left/Right/Up/Down` | Tile window in direction |
| `SUPER + Shift + Left/Right/Up/Down` | Move window in direction |
| `SUPER + Q` | Close active window |
| `SUPER + V` | Toggle floating |
| `SUPER + P` | Toggle pseudo-tiling |
| `SUPER + Space` | Toggle fullscreen |
| `SUPER + Shift + Space` | Toggle maximize |

## Application Launch

| Key | Action |
|-----|--------|
| `SUPER + Return` | Ghostty terminal |
| `SUPER + Shift + Return` | Warp terminal |
| `SUPER + Alt + Return` | Kitty terminal |
| `SUPER + R` | Rofi application launcher |
| `SUPER + W` | Rofi wallpaper picker |
| `SUPER + L` | Lock screen |

## Plugin Toggles

| Key | Action |
|-----|--------|
| `SUPER + G` | Toggle Hyprglass (magnifier) |
| `SUPER + T` | Toggle Hyprtrails (motion trails) |
| `SUPER + B` | Toggle Hyprbars (title bars) |
| `SUPER + C` | Toggle hypr-dynamic-cursors |
| `SUPER + F` | Toggle Hyprfocus (dim unfocused) |

## System Controls

| Key | Action |
|-----|--------|
| `SUPER + N` | Toggle notifications |
| `SUPER + Shift + N` | Toggle control center |
| `SUPER + D` | Toggle do-not-disturb |
| `Print` | Screenshot (selection) |
| `SUPER + Print` | Screenshot (full screen) |

## Configuration

Keybindings are defined in `~/.config/hypr/keybindings.conf` and sourced by the main Hyprland config.

```bash
# Reload keybindings
hyprctl reload

# List all active bindings
hyprctl binds
```

## Troubleshooting

- Keybinding not working: check for conflicts with `hyprctl binds | grep <key>`
- SUPER key not registering: verify no other compositor is grabbing it
- Plugin toggle has no effect: confirm plugin is loaded with `hyprctl plugins list`
