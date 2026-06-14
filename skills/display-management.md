# Display Management

Hypr-Setup uses kanshi for declarative multi-monitor profile management with automatic hot-plug detection and workspace assignment.

## Monitor Profiles

| Profile | Displays | Behavior |
|---------|----------|----------|
| laptop-only | Internal only | Full 10 workspaces on internal |
| laptop+one-external | Internal + 1 external | Split workspaces (5 each) |
| laptop+two-external | Internal + 2 external | Distributed workspaces |
| lid-closed-docked | External only (lid closed) | All workspaces on external |
| fallback | Any unrecognized | Mirror mode |

## How It Works

1. kanshi monitors for display connect/disconnect events
2. On hot-plug, matches current display combination against profiles
3. Applies matching profile within 2 seconds
4. Assigns minimum 5 workspaces per recognized monitor
5. Unrecognized monitors get fallback profile with default workspace assignment

## Configuration

Profile definitions: `~/.config/kanshi/config`

```ini
profile laptop-only {
    output eDP-1 enable mode 1920x1080 position 0,0
}

profile laptop+one-external {
    output eDP-1 enable mode 1920x1080 position 0,0
    output HDMI-A-1 enable mode 2560x1440 position 1920,0
}
```

## Key Commands

```bash
# Reload kanshi profiles
kanshictl reload

# Show current display layout
hyprctl monitors

# Manual display arrangement GUI
nwg-displays

# Force a specific profile
kanshictl switch <profile-name>
```

## Special Behaviors

- **Lid close with external**: Internal display disabled, workspaces migrate to external
- **Battery power**: External displays drop to 60Hz to conserve energy
- **Waybar**: Automatically appears on all active displays, updates within 2 seconds of connect/disconnect

## Troubleshooting

- Display not detected: check `hyprctl monitors` and `wlr-randr`
- Wrong profile applied: verify monitor serial numbers in kanshi config
- Workspaces stuck on disconnected display: `hyprctl dispatch moveworkspacetomonitor`
- Waybar missing on new display: restart Waybar with `killall waybar && waybar &`
- nwg-displays won't launch: ensure `wlr-randr` is installed
