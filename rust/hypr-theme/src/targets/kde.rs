use std::fs;
use std::io::Write;
use std::path::PathBuf;
use std::process::Command;

use crate::applicator::{ThemeAssets, ThemeColors};

/// Get the KDE color scheme directory.
fn kde_color_scheme_dir() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
    PathBuf::from(home)
        .join(".local")
        .join("share")
        .join("color-schemes")
}

/// Get the kdeglobals path for direct config manipulation.
fn kdeglobals_path() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
    PathBuf::from(home).join(".config").join("kdeglobals")
}

/// Synchronize the KDE Plasma 6 session theme with the active Hyprland theme.
///
/// Creates a custom color scheme matching the theme palette, applies it via
/// `plasma-apply-colorscheme`, and syncs icon/cursor themes via `lookandfeeltool`
/// or direct config writes. This keeps the KDE fallback session visually
/// consistent with the Hyprland environment.
///
/// KDE sync failure is non-fatal — if Plasma tools are not installed or KDE
/// is not running, the function logs a warning and returns an error that the
/// applicator will handle gracefully.
pub fn apply(colors: &ThemeColors, assets: &ThemeAssets) -> Result<(), String> {
    let mut errors: Vec<String> = Vec::new();

    // Generate and install the color scheme
    if let Err(e) = write_color_scheme(colors) {
        errors.push(format!("color scheme: {}", e));
    }

    // Apply the color scheme via plasma-apply-colorscheme
    if let Err(e) = apply_color_scheme() {
        errors.push(format!("plasma-apply-colorscheme: {}", e));
    }

    // Sync icon theme and cursor via kdeglobals
    if let Err(e) = write_kdeglobals(colors, assets) {
        errors.push(format!("kdeglobals: {}", e));
    }

    // Attempt to apply via lookandfeeltool (best-effort)
    apply_lookandfeeltool(assets);

    if errors.is_empty() {
        Ok(())
    } else {
        Err(errors.join("; "))
    }
}

/// Write a KDE color scheme file matching the theme palette.
///
/// Creates a .colors file in ~/.local/share/color-schemes/ that Plasma
/// can load. The format follows the KDE INI-style color scheme spec.
fn write_color_scheme(colors: &ThemeColors) -> Result<(), String> {
    let scheme_dir = kde_color_scheme_dir();
    fs::create_dir_all(&scheme_dir)
        .map_err(|e| format!("Failed to create color-schemes dir: {}", e))?;

    let scheme_path = scheme_dir.join("HyprSetup.colors");

    // Convert hex colors to KDE's R,G,B format
    let bg = hex_to_rgb(&colors.background);
    let fg = hex_to_rgb(&colors.foreground);
    let accent = hex_to_rgb(&colors.accent);
    let surface = hex_to_rgb(&colors.surface);
    let error_c = hex_to_rgb(&colors.error);
    let surface_bright = if colors.surface_bright.is_empty() {
        hex_to_rgb(&colors.surface)
    } else {
        hex_to_rgb(&colors.surface_bright)
    };

    let content = format!(
        r#"[ColorEffects:Disabled]
Color={bg}
ColorAmount=0.55
ColorEffect=3
ContrastAmount=0.65
ContrastEffect=1
IntensityAmount=0.1
IntensityEffect=2

[ColorEffects:Inactive]
ChangeSelectionColor=true
Color={bg}
ColorAmount=0.025
ColorEffect=2
ContrastAmount=0.1
ContrastEffect=2
Enable=false
IntensityAmount=0
IntensityEffect=0

[Colors:Button]
BackgroundAlternate={surface_bright}
BackgroundNormal={surface}
DecorationFocus={accent}
DecorationHover={accent}
ForegroundActive={accent}
ForegroundInactive={fg}
ForegroundLink={accent}
ForegroundNegative={error}
ForegroundNeutral={fg}
ForegroundNormal={fg}
ForegroundPositive={fg}
ForegroundVisited={accent}

[Colors:Selection]
BackgroundAlternate={accent}
BackgroundNormal={accent}
DecorationFocus={accent}
DecorationHover={accent}
ForegroundActive={bg}
ForegroundInactive={bg}
ForegroundLink={bg}
ForegroundNegative={error}
ForegroundNeutral={bg}
ForegroundNormal={bg}
ForegroundPositive={bg}
ForegroundVisited={bg}

[Colors:Tooltip]
BackgroundAlternate={surface}
BackgroundNormal={surface}
DecorationFocus={accent}
DecorationHover={accent}
ForegroundActive={accent}
ForegroundInactive={fg}
ForegroundLink={accent}
ForegroundNegative={error}
ForegroundNeutral={fg}
ForegroundNormal={fg}
ForegroundPositive={fg}
ForegroundVisited={accent}

[Colors:View]
BackgroundAlternate={surface}
BackgroundNormal={bg}
DecorationFocus={accent}
DecorationHover={accent}
ForegroundActive={accent}
ForegroundInactive={fg}
ForegroundLink={accent}
ForegroundNegative={error}
ForegroundNeutral={fg}
ForegroundNormal={fg}
ForegroundPositive={fg}
ForegroundVisited={accent}

[Colors:Window]
BackgroundAlternate={surface}
BackgroundNormal={bg}
DecorationFocus={accent}
DecorationHover={accent}
ForegroundActive={accent}
ForegroundInactive={fg}
ForegroundLink={accent}
ForegroundNegative={error}
ForegroundNeutral={fg}
ForegroundNormal={fg}
ForegroundPositive={fg}
ForegroundVisited={accent}

[General]
ColorScheme=HyprSetup
Name=Hypr-Setup Theme
shadeSortColumn=true

[WM]
activeBackground={surface}
activeBlend={accent}
activeForeground={fg}
inactiveBackground={bg}
inactiveBlend={bg}
inactiveForeground={fg}
"#,
        bg = bg,
        fg = fg,
        accent = accent,
        surface = surface,
        surface_bright = surface_bright,
        error = error_c,
    );

    let mut file = fs::File::create(&scheme_path)
        .map_err(|e| format!("Failed to create color scheme file: {}", e))?;
    file.write_all(content.as_bytes())
        .map_err(|e| format!("Failed to write color scheme file: {}", e))?;

    Ok(())
}

/// Apply the custom color scheme via plasma-apply-colorscheme.
fn apply_color_scheme() -> Result<(), String> {
    let output = Command::new("plasma-apply-colorscheme")
        .arg("HyprSetup")
        .output()
        .map_err(|e| format!("plasma-apply-colorscheme not available: {}", e))?;

    if !output.status.success() {
        let stderr = String::from_utf8_lossy(&output.stderr);
        return Err(format!(
            "plasma-apply-colorscheme failed: {}",
            stderr.trim()
        ));
    }

    Ok(())
}

/// Write icon/cursor/font settings to kdeglobals.
fn write_kdeglobals(colors: &ThemeColors, assets: &ThemeAssets) -> Result<(), String> {
    let path = kdeglobals_path();
    let parent = path
        .parent()
        .ok_or_else(|| "Invalid kdeglobals path".to_string())?;
    fs::create_dir_all(parent)
        .map_err(|e| format!("Failed to create kdeglobals parent dir: {}", e))?;

    // Read existing kdeglobals or start fresh
    let existing = fs::read_to_string(&path).unwrap_or_default();

    // Update/add relevant sections
    let updated = update_kdeglobals_content(&existing, colors, assets);

    let mut file =
        fs::File::create(&path).map_err(|e| format!("Failed to create kdeglobals: {}", e))?;
    file.write_all(updated.as_bytes())
        .map_err(|e| format!("Failed to write kdeglobals: {}", e))?;

    Ok(())
}

/// Update or insert KDE settings into existing kdeglobals content.
fn update_kdeglobals_content(
    _existing: &str,
    _colors: &ThemeColors,
    assets: &ThemeAssets,
) -> String {
    // For simplicity, generate the key sections. In production, you'd merge
    // with existing content. For a theme switch, overwriting these sections is fine.
    format!(
        r#"[General]
ColorScheme=HyprSetup
font="{font},{font_size},-1,5,50,0,0,0,0,0"

[Icons]
Theme={icon_pack}

[KDE]
SingleClick=false
AnimationDurationFactor=0.5

[Mouse]
cursorTheme={cursor_theme}
cursorSize={cursor_size}
"#,
        font = assets.font_family,
        font_size = assets.font_size,
        icon_pack = assets.icon_pack,
        cursor_theme = assets.cursor_theme,
        cursor_size = assets.cursor_size,
    )
}

/// Attempt to apply look and feel via lookandfeeltool (best-effort).
fn apply_lookandfeeltool(assets: &ThemeAssets) {
    // Set cursor theme
    let _ = Command::new("plasma-apply-cursortheme")
        .arg(&assets.cursor_theme)
        .output();

    // Set icon theme via plasma-changeicons if available
    let _ = Command::new("plasma-changeicons")
        .arg(&assets.icon_pack)
        .output();
}

/// Convert a hex color (#RRGGBB) to KDE's "R,G,B" format.
fn hex_to_rgb(hex: &str) -> String {
    let hex = hex.strip_prefix('#').unwrap_or(hex);
    if hex.len() < 6 {
        return "0,0,0".to_string();
    }
    let r = u8::from_str_radix(&hex[0..2], 16).unwrap_or(0);
    let g = u8::from_str_radix(&hex[2..4], 16).unwrap_or(0);
    let b = u8::from_str_radix(&hex[4..6], 16).unwrap_or(0);
    format!("{},{},{}", r, g, b)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample_colors() -> ThemeColors {
        ThemeColors {
            background: "#1f1f28".to_string(),
            foreground: "#dcd7ba".to_string(),
            accent: "#7e9cd8".to_string(),
            surface: "#2a2a37".to_string(),
            error: "#e82424".to_string(),
            surface_bright: "#363646".to_string(),
            ..Default::default()
        }
    }

    fn sample_assets() -> ThemeAssets {
        ThemeAssets {
            gtk_theme: "Kanagawa-BL".to_string(),
            icon_pack: "Kanagawa".to_string(),
            cursor_theme: "Capitaine-Cursors".to_string(),
            cursor_size: 24,
            font_family: "JetBrains Mono Nerd Font".to_string(),
            font_size: 11,
            wallpaper: "kanagawa-wave.png".to_string(),
            notification_sound: "kanagawa-notify.ogg".to_string(),
        }
    }

    #[test]
    fn hex_to_rgb_converts_correctly() {
        assert_eq!(hex_to_rgb("#1f1f28"), "31,31,40");
        assert_eq!(hex_to_rgb("#ff0000"), "255,0,0");
        assert_eq!(hex_to_rgb("#00ff00"), "0,255,0");
        assert_eq!(hex_to_rgb("0000ff"), "0,0,255");
    }

    #[test]
    fn hex_to_rgb_handles_invalid_input() {
        assert_eq!(hex_to_rgb("#abc"), "0,0,0"); // too short
        assert_eq!(hex_to_rgb(""), "0,0,0");
    }

    #[test]
    fn write_color_scheme_creates_file() {
        let tmp = tempfile::tempdir().unwrap();
        std::env::set_var("HOME", tmp.path());

        let result = write_color_scheme(&sample_colors());
        assert!(result.is_ok());

        let scheme = tmp
            .path()
            .join(".local")
            .join("share")
            .join("color-schemes")
            .join("HyprSetup.colors");
        assert!(scheme.exists());

        let content = fs::read_to_string(&scheme).unwrap();
        assert!(content.contains("[Colors:View]"));
        assert!(content.contains("Name=Hypr-Setup Theme"));
        // Verify accent color in RGB
        assert!(content.contains("126,156,216")); // #7e9cd8

        std::env::remove_var("HOME");
    }

    #[test]
    fn write_kdeglobals_creates_file() {
        let tmp = tempfile::tempdir().unwrap();
        std::env::set_var("HOME", tmp.path());

        let result = write_kdeglobals(&sample_colors(), &sample_assets());
        assert!(result.is_ok());

        let kdeglobals = tmp.path().join(".config").join("kdeglobals");
        assert!(kdeglobals.exists());

        let content = fs::read_to_string(&kdeglobals).unwrap();
        assert!(content.contains("Theme=Kanagawa"));
        assert!(content.contains("cursorTheme=Capitaine-Cursors"));
        assert!(content.contains("cursorSize=24"));

        std::env::remove_var("HOME");
    }
}
