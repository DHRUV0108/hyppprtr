# Hyprland Plugins

Hypr-Setup installs and configures 8 Hyprland plugins via hyprpm to extend the compositor with visual effects and workflow enhancements.

## Installed Plugins

| Plugin | Purpose | Toggle Keybinding |
|--------|---------|-------------------|
| Hyprglass | Magnification lens effect | `SUPER + G` |
| Hyprtrails | Window motion trails | `SUPER + T` |
| Hyprspace | Overview/exposé mode | `SUPER + Tab` |
| Hyprexpo | Workspace grid overview | `SUPER + E` |
| Hyprbars | Window title bars | `SUPER + B` |
| hypr-dynamic-cursors | Animated cursor effects | `SUPER + C` |
| Hyprfocus | Dim unfocused windows | `SUPER + F` |
| Hyprwinwrap | App/shader as wallpaper | N/A (wallpaper system) |

## Plugin Management

```bash
# List installed plugins
hyprpm list

# Update plugins
hyprpm update

# Reload plugins without restart
hyprctl reload

# Check plugin status
hyprctl plugins list
```

## Configuration

Plugin configs live in `~/.config/hypr/plugins.conf` and are sourced by the main `hyprland.conf`.

Each plugin has its own section:
```ini
plugin {
    hyprbars {
        bar_height = 28
        bar_color = rgb(1e1e2e)
        bar_text_font = JetBrains Mono Nerd Font
    }
}
```

## Animation Integration

Plugins respect the spring-based animation system configured in `animations.conf`:
- Window open/close: spring duration < 300ms
- Workspace transitions: custom bezier curves
- Plugin-specific effects inherit global animation timing

## Troubleshooting

- Plugin fails to load: check `hyprctl plugins list` for error messages
- Visual glitches: disable individual plugins with toggle keybinding to isolate
- Plugin crashes compositor: remove from `plugins.conf` and run `hyprpm remove <plugin>`
- After Hyprland update: rebuild plugins with `hyprpm update`
- Check Hyprland log: `cat /tmp/hypr/$HYPRLAND_INSTANCE_SIGNATURE/hyprland.log`
