use std::fs;
use std::io::Write;
use std::path::PathBuf;
use std::process::Command;

use crate::applicator::{ThemeAssets, ThemeColors};

/// Get the GTK-3 settings path.
fn gtk3_settings_path() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
    PathBuf::from(home).join(".config").join("gtk-3.0").join("settings.ini")
}

/// Get the GTK-4 settings path.
fn gtk4_settings_path() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
    PathBuf::from(home).join(".config").join("gtk-4.0").join("settings.ini")
}

/// Get the cursor theme index path for XDG default.
fn cursor_index_path() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
    PathBuf::from(home).join(".icons").join("default").join("index.theme")
}

/// Apply GTK theme, icon pack, and cursor theme.
///
/// Updates gsettings (if available) and writes GTK-3/4 configuration files
/// with the specified theme assets and color overrides. Also sets cursor
/// theme via index.theme for XDG compatibility.
pub fn apply(colors: &ThemeColors, assets: &ThemeAssets) -> Result<(), String> {
    let mut errors: Vec<String> = Vec::new();

    // Write GTK-3 settings.ini
    if let Err(e) = write_gtk_settings(&gtk3_settings_path(), colors, assets) {
        errors.push(format!("gtk-3: {}", e));
    }

    // Write GTK-4 settings.ini
    if let Err(e) = write_gtk_settings(&gtk4_settings_path(), colors, assets) {
        errors.push(format!("gtk-4: {}", e));
    }

    // Write cursor index.theme for XDG default
    if let Err(e) = write_cursor_index(assets) {
        errors.push(format!("cursor index: {}", e));
    }

    // Attempt gsettings updates (best-effort, may not be available on headless)
    apply_gsettings(assets);

    // Set cursor size via Hyprland env (best-effort)
    set_hyprctl_cursor(assets);

    if errors.is_empty() {
        Ok(())
    } else {
        Err(errors.join("; "))
    }
}

/// Write a GTK settings.ini file (shared format for GTK-3 and GTK-4).
fn write_gtk_settings(path: &PathBuf, _colors: &ThemeColors, assets: &ThemeAssets) -> Result<(), String> {
    let parent = path
        .parent()
        .ok_or_else(|| "Invalid GTK settings path".to_string())?;
    fs::create_dir_all(parent)
        .map_err(|e| format!("Failed to create GTK config dir: {}", e))?;

    let content = format!(
        r#"[Settings]
gtk-theme-name={gtk_theme}
gtk-icon-theme-name={icon_pack}
gtk-cursor-theme-name={cursor_theme}
gtk-cursor-theme-size={cursor_size}
gtk-font-name={font_family} {font_size}
gtk-application-prefer-dark-theme=1
gtk-enable-animations=1
"#,
        gtk_theme = assets.gtk_theme,
        icon_pack = assets.icon_pack,
        cursor_theme = assets.cursor_theme,
        cursor_size = assets.cursor_size,
        font_family = assets.font_family,
        font_size = assets.font_size,
    );

    let mut file =
        fs::File::create(path).map_err(|e| format!("Failed to create settings.ini: {}", e))?;
    file.write_all(content.as_bytes())
        .map_err(|e| format!("Failed to write settings.ini: {}", e))?;

    Ok(())
}

/// Write ~/.icons/default/index.theme to set the XDG default cursor.
fn write_cursor_index(assets: &ThemeAssets) -> Result<(), String> {
    let path = cursor_index_path();
    let parent = path
        .parent()
        .ok_or_else(|| "Invalid cursor index path".to_string())?;
    fs::create_dir_all(parent)
        .map_err(|e| format!("Failed to create cursor index dir: {}", e))?;

    let content = format!(
        r#"[Icon Theme]
Name=Default
Comment=Default Cursor Theme
Inherits={cursor_theme}
"#,
        cursor_theme = assets.cursor_theme,
    );

    let mut file =
        fs::File::create(&path).map_err(|e| format!("Failed to create cursor index.theme: {}", e))?;
    file.write_all(content.as_bytes())
        .map_err(|e| format!("Failed to write cursor index.theme: {}", e))?;

    Ok(())
}

/// Apply settings via gsettings (best-effort — won't fail if gsettings unavailable).
fn apply_gsettings(assets: &ThemeAssets) {
    let settings = [
        ("org.gnome.desktop.interface", "gtk-theme", &assets.gtk_theme),
        ("org.gnome.desktop.interface", "icon-theme", &assets.icon_pack),
        (
            "org.gnome.desktop.interface",
            "cursor-theme",
            &assets.cursor_theme,
        ),
        (
            "org.gnome.desktop.interface",
            "font-name",
            &format!("{} {}", assets.font_family, assets.font_size),
        ),
    ];

    for (schema, key, value) in &settings {
        let _ = Command::new("gsettings")
            .args(["set", schema, key, value])
            .output();
    }

    // Cursor size is a uint, set separately
    let _ = Command::new("gsettings")
        .args([
            "set",
            "org.gnome.desktop.interface",
            "cursor-size",
            &assets.cursor_size.to_string(),
        ])
        .output();

    // Prefer dark color scheme
    let _ = Command::new("gsettings")
        .args([
            "set",
            "org.gnome.desktop.interface",
            "color-scheme",
            "prefer-dark",
        ])
        .output();
}

/// Set cursor theme via hyprctl for live session updates.
fn set_hyprctl_cursor(assets: &ThemeAssets) {
    let _ = Command::new("hyprctl")
        .args([
            "setcursor",
            &assets.cursor_theme,
            &assets.cursor_size.to_string(),
        ])
        .output();
}

#[cfg(test)]
mod tests {
    use super::*;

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

    fn sample_colors() -> ThemeColors {
        ThemeColors {
            background: "#1f1f28".to_string(),
            foreground: "#dcd7ba".to_string(),
            accent: "#7e9cd8".to_string(),
            surface: "#2a2a37".to_string(),
            error: "#e82424".to_string(),
            ..Default::default()
        }
    }

    #[test]
    fn apply_creates_gtk_settings_files() {
        let tmp = tempfile::tempdir().unwrap();
        std::env::set_var("HOME", tmp.path());

        let result = apply(&sample_colors(), &sample_assets());
        assert!(result.is_ok());

        // Verify GTK-3 settings
        let gtk3 = tmp.path().join(".config").join("gtk-3.0").join("settings.ini");
        assert!(gtk3.exists());
        let content = fs::read_to_string(&gtk3).unwrap();
        assert!(content.contains("gtk-theme-name=Kanagawa-BL"));
        assert!(content.contains("gtk-icon-theme-name=Kanagawa"));
        assert!(content.contains("gtk-cursor-theme-name=Capitaine-Cursors"));
        assert!(content.contains("gtk-cursor-theme-size=24"));

        // Verify GTK-4 settings
        let gtk4 = tmp.path().join(".config").join("gtk-4.0").join("settings.ini");
        assert!(gtk4.exists());

        // Verify cursor index.theme
        let cursor = tmp.path().join(".icons").join("default").join("index.theme");
        assert!(cursor.exists());
        let content = fs::read_to_string(&cursor).unwrap();
        assert!(content.contains("Inherits=Capitaine-Cursors"));

        std::env::remove_var("HOME");
    }

    #[test]
    fn write_gtk_settings_produces_correct_format() {
        let tmp = tempfile::tempdir().unwrap();
        let path = tmp.path().join("settings.ini");
        let result = write_gtk_settings(&path, &sample_colors(), &sample_assets());
        assert!(result.is_ok());

        let content = fs::read_to_string(&path).unwrap();
        assert!(content.starts_with("[Settings]"));
        assert!(content.contains("gtk-application-prefer-dark-theme=1"));
    }
}
