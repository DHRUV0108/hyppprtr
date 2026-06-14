use std::fs;
use std::io::Write;
use std::path::PathBuf;

use crate::applicator::ThemeColors;

/// Get the Ghostty config path.
fn ghostty_config_path() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
    PathBuf::from(home).join(".config").join("ghostty").join("config")
}

/// Get the Warp theme path.
fn warp_theme_path() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
    PathBuf::from(home)
        .join(".local")
        .join("share")
        .join("warp")
        .join("themes")
        .join("hypr-setup.yaml")
}

/// Get the Kitty config path.
fn kitty_config_path() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
    PathBuf::from(home)
        .join(".config")
        .join("kitty")
        .join("current-theme.conf")
}

/// Template path for terminal configs (can be overridden via HYPR_CONFIG_DIR env).
fn get_template_dir() -> PathBuf {
    std::env::var("HYPR_CONFIG_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|_| PathBuf::from("/usr/share/hypr-setup/config"))
}

/// Derive ANSI 16-color palette from the theme colors.
/// Maps theme semantic colors to standard terminal color indices.
fn ansi_palette(colors: &ThemeColors) -> [String; 16] {
    let black = if colors.surface_dim.is_empty() {
        colors.background.clone()
    } else {
        colors.surface_dim.clone()
    };
    let bright_black = colors.surface.clone();

    [
        // Normal 0-7
        black,                   // 0: black
        colors.red.clone(),      // 1: red
        colors.green.clone(),    // 2: green
        colors.yellow.clone(),   // 3: yellow
        colors.blue.clone(),     // 4: blue
        colors.magenta.clone(),  // 5: magenta
        colors.cyan.clone(),     // 6: cyan
        colors.foreground.clone(), // 7: white
        // Bright 8-15
        bright_black,            // 8: bright black
        if colors.orange.is_empty() { colors.red.clone() } else { colors.orange.clone() }, // 9: bright red
        colors.success.clone(),  // 10: bright green
        colors.warning.clone(),  // 11: bright yellow
        colors.accent.clone(),   // 12: bright blue
        if colors.pink.is_empty() { colors.magenta.clone() } else { colors.pink.clone() }, // 13: bright magenta
        if colors.teal.is_empty() { colors.cyan.clone() } else { colors.teal.clone() }, // 14: bright cyan
        if colors.on_background.is_empty() { colors.foreground.clone() } else { colors.on_background.clone() }, // 15: bright white
    ]
}

/// Apply theme colors to terminal emulator configurations.
///
/// Updates configs for Ghostty, Warp, and Kitty with the palette from
/// the active theme. Each terminal is best-effort: failure on one does
/// not prevent the others from being updated.
pub fn apply(colors: &ThemeColors) -> Result<(), String> {
    let mut errors: Vec<String> = Vec::new();

    if let Err(e) = apply_ghostty(colors) {
        errors.push(format!("ghostty: {}", e));
    }

    if let Err(e) = apply_warp(colors) {
        errors.push(format!("warp: {}", e));
    }

    if let Err(e) = apply_kitty(colors) {
        errors.push(format!("kitty: {}", e));
    }

    if errors.is_empty() {
        Ok(())
    } else {
        Err(errors.join("; "))
    }
}

/// Write Ghostty terminal config with theme colors.
fn apply_ghostty(colors: &ThemeColors) -> Result<(), String> {
    let config_path = ghostty_config_path();
    let parent = config_path
        .parent()
        .ok_or_else(|| "Invalid ghostty config path".to_string())?;
    fs::create_dir_all(parent)
        .map_err(|e| format!("Failed to create ghostty config dir: {}", e))?;

    let template_path = get_template_dir().join("terminals").join("ghostty.conf");
    let palette = ansi_palette(colors);
    let cursor = if colors.accent.is_empty() {
        &colors.foreground
    } else {
        &colors.accent
    };

    let content = if template_path.exists() {
        let template = fs::read_to_string(&template_path)
            .map_err(|e| format!("Failed to read ghostty template: {}", e))?;
        substitute_template(&template, colors, &palette, cursor)
    } else {
        generate_ghostty_config(colors, &palette, cursor)
    };

    let mut file =
        fs::File::create(&config_path).map_err(|e| format!("Failed to create ghostty config: {}", e))?;
    file.write_all(content.as_bytes())
        .map_err(|e| format!("Failed to write ghostty config: {}", e))?;

    Ok(())
}

/// Write Warp terminal theme YAML with theme colors.
fn apply_warp(colors: &ThemeColors) -> Result<(), String> {
    let theme_path = warp_theme_path();
    let parent = theme_path
        .parent()
        .ok_or_else(|| "Invalid warp theme path".to_string())?;
    fs::create_dir_all(parent)
        .map_err(|e| format!("Failed to create warp themes dir: {}", e))?;

    let template_path = get_template_dir().join("terminals").join("warp.yaml");
    let palette = ansi_palette(colors);
    let cursor = if colors.accent.is_empty() {
        &colors.foreground
    } else {
        &colors.accent
    };

    let content = if template_path.exists() {
        let template = fs::read_to_string(&template_path)
            .map_err(|e| format!("Failed to read warp template: {}", e))?;
        substitute_template(&template, colors, &palette, cursor)
    } else {
        generate_warp_config(colors, &palette, cursor)
    };

    let mut file =
        fs::File::create(&theme_path).map_err(|e| format!("Failed to create warp theme: {}", e))?;
    file.write_all(content.as_bytes())
        .map_err(|e| format!("Failed to write warp theme: {}", e))?;

    Ok(())
}

/// Write Kitty terminal color config with theme colors.
fn apply_kitty(colors: &ThemeColors) -> Result<(), String> {
    let config_path = kitty_config_path();
    let parent = config_path
        .parent()
        .ok_or_else(|| "Invalid kitty config path".to_string())?;
    fs::create_dir_all(parent)
        .map_err(|e| format!("Failed to create kitty config dir: {}", e))?;

    let template_path = get_template_dir().join("terminals").join("kitty.conf");
    let palette = ansi_palette(colors);
    let cursor = if colors.accent.is_empty() {
        &colors.foreground
    } else {
        &colors.accent
    };

    let content = if template_path.exists() {
        let template = fs::read_to_string(&template_path)
            .map_err(|e| format!("Failed to read kitty template: {}", e))?;
        substitute_template(&template, colors, &palette, cursor)
    } else {
        generate_kitty_config(colors, &palette, cursor)
    };

    let mut file =
        fs::File::create(&config_path).map_err(|e| format!("Failed to create kitty config: {}", e))?;
    file.write_all(content.as_bytes())
        .map_err(|e| format!("Failed to write kitty config: {}", e))?;

    // Signal kitty to reload config (best-effort)
    let _ = std::process::Command::new("pkill")
        .args(["-SIGUSR1", "kitty"])
        .output();

    Ok(())
}

/// Substitute all {{theme_*}} placeholders in a template.
fn substitute_template(template: &str, colors: &ThemeColors, palette: &[String; 16], cursor: &str) -> String {
    let selection_bg = if colors.overlay.is_empty() {
        &colors.surface
    } else {
        &colors.overlay
    };

    template
        .replace("{{theme_background}}", &colors.background)
        .replace("{{theme_foreground}}", &colors.foreground)
        .replace("{{theme_cursor}}", cursor)
        .replace("{{theme_cursor_text}}", &colors.background)
        .replace("{{theme_selection_background}}", selection_bg)
        .replace("{{theme_selection_foreground}}", &colors.foreground)
        .replace("{{theme_accent}}", &colors.accent)
        .replace("{{theme_surface}}", &colors.surface)
        .replace("{{theme_color0}}", &palette[0])
        .replace("{{theme_color1}}", &palette[1])
        .replace("{{theme_color2}}", &palette[2])
        .replace("{{theme_color3}}", &palette[3])
        .replace("{{theme_color4}}", &palette[4])
        .replace("{{theme_color5}}", &palette[5])
        .replace("{{theme_color6}}", &palette[6])
        .replace("{{theme_color7}}", &palette[7])
        .replace("{{theme_color8}}", &palette[8])
        .replace("{{theme_color9}}", &palette[9])
        .replace("{{theme_color10}}", &palette[10])
        .replace("{{theme_color11}}", &palette[11])
        .replace("{{theme_color12}}", &palette[12])
        .replace("{{theme_color13}}", &palette[13])
        .replace("{{theme_color14}}", &palette[14])
        .replace("{{theme_color15}}", &palette[15])
}

/// Generate Ghostty config without a template.
fn generate_ghostty_config(colors: &ThemeColors, palette: &[String; 16], cursor: &str) -> String {
    let selection_bg = if colors.overlay.is_empty() {
        &colors.surface
    } else {
        &colors.overlay
    };

    format!(
        r#"# Ghostty Terminal Theme — auto-generated by hypr-theme
# Do not edit manually; changes will be overwritten on theme switch.

font-family = JetBrains Mono Nerd Font
font-size = 12

window-padding-x = 12
window-padding-y = 12
background-opacity = 0.95
window-decoration = false

background = {bg}
foreground = {fg}
cursor-color = {cursor}
selection-background = {sel_bg}
selection-foreground = {sel_fg}

palette = 0={c0}
palette = 1={c1}
palette = 2={c2}
palette = 3={c3}
palette = 4={c4}
palette = 5={c5}
palette = 6={c6}
palette = 7={c7}
palette = 8={c8}
palette = 9={c9}
palette = 10={c10}
palette = 11={c11}
palette = 12={c12}
palette = 13={c13}
palette = 14={c14}
palette = 15={c15}

confirm-close-surface = false
copy-on-select = clipboard
mouse-hide-while-typing = true
"#,
        bg = colors.background,
        fg = colors.foreground,
        cursor = cursor,
        sel_bg = selection_bg,
        sel_fg = colors.foreground,
        c0 = palette[0], c1 = palette[1], c2 = palette[2], c3 = palette[3],
        c4 = palette[4], c5 = palette[5], c6 = palette[6], c7 = palette[7],
        c8 = palette[8], c9 = palette[9], c10 = palette[10], c11 = palette[11],
        c12 = palette[12], c13 = palette[13], c14 = palette[14], c15 = palette[15],
    )
}

/// Generate Warp theme YAML without a template.
fn generate_warp_config(colors: &ThemeColors, palette: &[String; 16], cursor: &str) -> String {
    let selection_bg = if colors.overlay.is_empty() {
        &colors.surface
    } else {
        &colors.overlay
    };

    format!(
        r#"# Warp Terminal Theme — auto-generated by hypr-theme
# Do not edit manually; changes will be overwritten on theme switch.

theme:
  name: "hypr-setup"
  background: "{bg}"
  foreground: "{fg}"
  cursor: "{cursor}"
  selection_background: "{sel_bg}"
  selection_foreground: "{sel_fg}"
  ansi:
    black: "{c0}"
    red: "{c1}"
    green: "{c2}"
    yellow: "{c3}"
    blue: "{c4}"
    magenta: "{c5}"
    cyan: "{c6}"
    white: "{c7}"
  ansi_bright:
    black: "{c8}"
    red: "{c9}"
    green: "{c10}"
    yellow: "{c11}"
    blue: "{c12}"
    magenta: "{c13}"
    cyan: "{c14}"
    white: "{c15}"

font:
  family: "JetBrains Mono Nerd Font"
  size: 12

window:
  opacity: 0.95
  blur: true
  padding:
    x: 12
    y: 12
"#,
        bg = colors.background,
        fg = colors.foreground,
        cursor = cursor,
        sel_bg = selection_bg,
        sel_fg = colors.foreground,
        c0 = palette[0], c1 = palette[1], c2 = palette[2], c3 = palette[3],
        c4 = palette[4], c5 = palette[5], c6 = palette[6], c7 = palette[7],
        c8 = palette[8], c9 = palette[9], c10 = palette[10], c11 = palette[11],
        c12 = palette[12], c13 = palette[13], c14 = palette[14], c15 = palette[15],
    )
}

/// Generate Kitty color config without a template.
fn generate_kitty_config(colors: &ThemeColors, palette: &[String; 16], cursor: &str) -> String {
    let selection_bg = if colors.overlay.is_empty() {
        &colors.surface
    } else {
        &colors.overlay
    };

    format!(
        r#"# Kitty Terminal Theme — auto-generated by hypr-theme
# Do not edit manually; changes will be overwritten on theme switch.

background {bg}
foreground {fg}
cursor     {cursor}
cursor_text_color {cursor_text}
selection_background {sel_bg}
selection_foreground {sel_fg}

color0  {c0}
color1  {c1}
color2  {c2}
color3  {c3}
color4  {c4}
color5  {c5}
color6  {c6}
color7  {c7}

color8  {c8}
color9  {c9}
color10 {c10}
color11 {c11}
color12 {c12}
color13 {c13}
color14 {c14}
color15 {c15}

active_tab_background   {accent}
active_tab_foreground   {bg}
inactive_tab_background {surface}
inactive_tab_foreground {fg}
tab_bar_background      {bg}
"#,
        bg = colors.background,
        fg = colors.foreground,
        cursor = cursor,
        cursor_text = colors.background,
        sel_bg = selection_bg,
        sel_fg = colors.foreground,
        accent = colors.accent,
        surface = colors.surface,
        c0 = palette[0], c1 = palette[1], c2 = palette[2], c3 = palette[3],
        c4 = palette[4], c5 = palette[5], c6 = palette[6], c7 = palette[7],
        c8 = palette[8], c9 = palette[9], c10 = palette[10], c11 = palette[11],
        c12 = palette[12], c13 = palette[13], c14 = palette[14], c15 = palette[15],
    )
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
            warning: "#ff9e3b".to_string(),
            success: "#76946a".to_string(),
            red: "#e82424".to_string(),
            green: "#76946a".to_string(),
            yellow: "#e6c384".to_string(),
            blue: "#7e9cd8".to_string(),
            magenta: "#957fb8".to_string(),
            cyan: "#7fb4ca".to_string(),
            orange: "#ff9e3b".to_string(),
            pink: "#d27e99".to_string(),
            teal: "#6a9589".to_string(),
            surface_dim: "#16161d".to_string(),
            overlay: "#727169".to_string(),
            on_background: "#dcd7ba".to_string(),
            ..Default::default()
        }
    }

    #[test]
    fn ansi_palette_produces_16_colors() {
        let colors = sample_colors();
        let palette = ansi_palette(&colors);
        assert_eq!(palette.len(), 16);
        assert_eq!(palette[0], "#16161d"); // surface_dim as black
        assert_eq!(palette[1], "#e82424"); // red
        assert_eq!(palette[4], "#7e9cd8"); // blue
        assert_eq!(palette[12], "#7e9cd8"); // accent as bright blue
    }

    #[test]
    fn apply_creates_all_terminal_configs() {
        let tmp = tempfile::tempdir().unwrap();
        std::env::set_var("HOME", tmp.path());

        let colors = sample_colors();
        let result = apply(&colors);
        assert!(result.is_ok());

        // Check ghostty config exists
        let ghostty = tmp.path().join(".config").join("ghostty").join("config");
        assert!(ghostty.exists());
        let content = fs::read_to_string(&ghostty).unwrap();
        assert!(content.contains("#1f1f28")); // background
        assert!(content.contains("#dcd7ba")); // foreground

        // Check warp theme exists
        let warp = tmp.path().join(".local").join("share").join("warp").join("themes").join("hypr-setup.yaml");
        assert!(warp.exists());
        let content = fs::read_to_string(&warp).unwrap();
        assert!(content.contains("#1f1f28"));

        // Check kitty config exists
        let kitty = tmp.path().join(".config").join("kitty").join("current-theme.conf");
        assert!(kitty.exists());
        let content = fs::read_to_string(&kitty).unwrap();
        assert!(content.contains("#7e9cd8")); // accent

        std::env::remove_var("HOME");
    }

    #[test]
    fn substitute_template_replaces_all_placeholders() {
        let colors = sample_colors();
        let palette = ansi_palette(&colors);
        let template = "bg={{theme_background}} fg={{theme_foreground}} c0={{theme_color0}}";
        let result = substitute_template(template, &colors, &palette, &colors.accent);
        assert_eq!(result, "bg=#1f1f28 fg=#dcd7ba c0=#16161d");
    }
}
