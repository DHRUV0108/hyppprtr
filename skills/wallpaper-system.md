# Wallpaper System

Hypr-Setup manages desktop wallpapers through three backends supporting static images, video, and GLSL shaders, with smooth transitions and per-monitor assignment.

## Backends

| Backend | Use Case | Formats |
|---------|----------|---------|
| swww | Static images + animated transitions | PNG, JPG, WEBP, GIF |
| mpvpaper | Video wallpapers | MP4, WEBM, MKV |
| Hyprwinwrap | GLSL shaders, app-as-wallpaper | GLSL, any window |

## Commands

```bash
# Set static wallpaper with transition
swww img ~/Pictures/wallpapers/mountain.png --transition-type grow

# Set video wallpaper
mpvpaper '*' ~/Pictures/wallpapers/video.mp4 --loop

# Launch wallpaper picker (rofi with thumbnails)
# Bound to SUPER + W

# Start swww daemon (required for transitions)
swww-daemon &

# Check active wallpaper backend
pgrep -la 'swww|mpvpaper|Hyprwinwrap'
```

## Rofi Wallpaper Picker

A rofi-based selector with thumbnail previews (≤256x256) for browsing wallpapers in `~/Pictures/wallpapers/`. Supports:
- Preview before applying
- Filtering by filename
- Shows current backend per image type

## Slideshow Mode

- Default interval: 15 minutes
- Minimum interval: 1 minute (60 seconds)
- Random mode available (shuffles wallpaper order)
- Configurable via wallpaper config

## Per-Monitor Assignment

In multi-display setups, each monitor can have an independent wallpaper with a different backend. Only one backend is active per monitor at any time — switching types kills the previous backend first.

## Integration with Theme Engine

When `hypr-theme apply <name>` runs:
1. Theme Engine reads the wallpaper path from the theme definition
2. Terminates any existing backend on the target monitor
3. Launches swww with the theme's wallpaper and a grow transition
4. Transition completes within 1 second

## Wallpaper Directories

- Bundled wallpapers: `~/Pictures/wallpapers/`
- Theme wallpapers: `/usr/share/hypr-setup/themes/<name>/`
- Matugen generated: `~/.cache/hypr-setup/matugen/`

## Troubleshooting

- Black screen: ensure `swww-daemon` is running (`swww-daemon &`)
- Transition not smooth: check if another backend is still running on that monitor
- Video wallpaper audio: mpvpaper runs with `--mute` by default; check config if audio leaks
- Thumbnails not generating: verify `magick` (ImageMagick) is installed for the rofi picker
- Backend conflict: kill all backends first with `pkill swww; pkill mpvpaper`
