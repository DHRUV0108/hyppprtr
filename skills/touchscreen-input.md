# Touchscreen & Input

Hypr-Setup configures multi-touch gestures, on-screen keyboard, and camera support for the HP EliteBook 840 G1's touchscreen and webcam.

## Touch Gestures (Hyprgrass)

| Gesture | Action |
|---------|--------|
| Three-finger swipe left/right | Switch workspace |
| Three-finger swipe up | Workspace overview |
| Pinch-to-zoom | Scale active window |
| Two-finger scroll | Natural scrolling |
| Long press | Right-click equivalent |

## On-Screen Keyboard (wvkbd)

The virtual keyboard automatically shows/hides based on input context:
- **Show**: When a text input field receives focus (within 500ms)
- **Hide**: When a physical key is pressed (within 300ms)
- **Themed**: Colors match the active desktop theme

```bash
# Manually toggle on-screen keyboard
pkill wvkbd || wvkbd-mobintl

# Check if wvkbd is running
pgrep wvkbd
```

## Camera Configuration

- **v4l2-loopback**: Virtual camera device creation for screen sharing as camera
- **cameractrls**: Webcam parameter adjustment (brightness, contrast, white balance)
- **xdg-desktop-portal-hyprland**: PipeWire-based screen sharing for video calls

```bash
# List camera devices
v4l2-ctl --list-devices

# Adjust webcam settings
cameractrls

# Check PipeWire screen sharing
pw-cli list-objects | grep -i screen

# Test virtual camera
ffplay /dev/video0
```

## Hardware Detection

The installer automatically detects hardware presence:
- If no touchscreen → Hyprgrass and wvkbd configuration is skipped
- If no camera → v4l2-loopback and cameractrls are skipped
- Detection logged to installer log for debugging

```bash
# Check for touchscreen
hyprctl devices | grep -i touch

# Check for camera
ls /dev/video*
```

## Video Call Setup

For video calls (Zoom, Meet, Teams) in browsers:
1. xdg-desktop-portal-hyprland handles screen sharing requests
2. PipeWire provides the audio/video pipeline
3. Camera accessed through v4l2 device
4. Virtual camera via v4l2-loopback for OBS-style compositing

## Troubleshooting

- Touch not responding: check `hyprctl devices` for the input device
- Gestures not working: verify Hyprgrass is loaded (`hyprctl plugins list`)
- Keyboard won't hide: ensure physical keyboard events reach wvkbd daemon
- Camera permission denied: check AppArmor profile for the browser
- Screen share black: verify `xdg-desktop-portal-hyprland` is running
- Camera settings reset: save cameractrls profile with `cameractrls --save`
