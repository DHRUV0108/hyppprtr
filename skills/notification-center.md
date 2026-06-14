# Notification Center

Hypr-Setup uses SwayNC as a macOS-style notification and control center with themed cards, animations, and quick-settings toggles.

## Features

- Notification cards with rounded corners (12px), background blur, and app grouping
- Slide-in animation (300ms) with 5-second auto-dismiss
- Control center panel with system toggles
- Do-not-disturb mode (suppresses alerts, queues for history)
- 24-hour notification history (max 100 entries)
- Notification actions: reply, dismiss, expand

## Control Center Toggles

The slide-down panel includes quick-access toggles for:
- WiFi on/off
- Bluetooth on/off
- Brightness slider
- Volume slider
- Night light (blue light filter)
- Do-not-disturb mode
- Theme switching (cycles themes)
- Power options (lock, suspend, reboot, shutdown)

## Commands

```bash
# Toggle notification center
swaync-client -t

# Toggle control center
swaync-client -t -sw

# Toggle do-not-disturb
swaync-client -d

# Clear all notifications
swaync-client -C

# Get notification count
swaync-client -c

# Reload configuration
swaync-client -R
```

## Configuration

- Behavior config: `~/.config/swaync/config.json`
- Theme stylesheet: `~/.config/swaync/style.css`

The stylesheet is updated by the theme engine when themes are switched, matching colors to the active desktop theme.

## Keybindings

| Key | Action |
|-----|--------|
| `SUPER + N` | Toggle notification panel |
| `SUPER + Shift + N` | Toggle control center |
| `SUPER + D` | Toggle do-not-disturb |

## Troubleshooting

- Notifications not showing: check `systemctl --user status swaync`
- Wrong colors after theme switch: run `swaync-client -R` to reload style
- Animations laggy: reduce blur passes in `style.css`
- History missing: verify `max-history` setting in `config.json` (default 100)
