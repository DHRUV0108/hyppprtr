use std::fs;
use std::io::Write;
use std::path::PathBuf;

use crate::applicator::ThemeColors;

/// Get the starship.toml config path.
fn starship_config_path() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
    PathBuf::from(home).join(".config").join("starship.toml")
}

/// Get the template path for starship.toml.
fn get_template_path() -> PathBuf {
    std::env::var("HYPR_CONFIG_DIR")
        .map(|d| PathBuf::from(d).join("shell").join("starship.toml"))
        .unwrap_or_else(|_| PathBuf::from("/usr/share/hypr-setup/config/shell/starship.toml"))
}

/// Apply theme palette to Starship prompt configuration.
///
/// Updates the `[palettes.hypr-theme]` section in starship.toml with colors
/// from the active theme. If a template exists, substitutes placeholders.
/// Otherwise, patches only the palette section in the existing config.
pub fn apply(colors: &ThemeColors) -> Result<(), String> {
    let config_path = starship_config_path();
    let parent = config_path
        .parent()
        .ok_or_else(|| "Invalid starship config path".to_string())?;
    fs::create_dir_all(parent)
        .map_err(|e| format!("Failed to create starship config dir: {}", e))?;

    let template_path = get_template_path();

    if template_path.exists() {
        // Template-based approach: substitute placeholders in the full template
        let template = fs::read_to_string(&template_path)
            .map_err(|e| format!("Failed to read starship template: {}", e))?;
        let content = substitute_colors(&template, colors);
        let mut file = fs::File::create(&config_path)
            .map_err(|e| format!("Failed to create starship.toml: {}", e))?;
        file.write_all(content.as_bytes())
            .map_err(|e| format!("Failed to write starship.toml: {}", e))?;
    } else if config_path.exists() {
        // Patch existing config: update or insert the palette section
        let existing = fs::read_to_string(&config_path)
            .map_err(|e| format!("Failed to read starship.toml: {}", e))?;
        let updated = patch_palette_section(&existing, colors);
        let mut file = fs::File::create(&config_path)
            .map_err(|e| format!("Failed to write starship.toml: {}", e))?;
        file.write_all(updated.as_bytes())
            .map_err(|e| format!("Failed to write starship.toml: {}", e))?;
    } else {
        // No template or existing config — generate a minimal config with palette
        let content = generate_minimal_config(colors);
        let mut file = fs::File::create(&config_path)
            .map_err(|e| format!("Failed to create starship.toml: {}", e))?;
        file.write_all(content.as_bytes())
            .map_err(|e| format!("Failed to write starship.toml: {}", e))?;
    }

    Ok(())
}

/// Substitute all {{theme_*}} placeholders in the starship template.
fn substitute_colors(template: &str, colors: &ThemeColors) -> String {
    let info_color = if colors.blue.is_empty() {
        &colors.accent
    } else {
        &colors.blue
    };

    template
        .replace("{{theme_foreground}}", &colors.foreground)
        .replace("{{theme_background}}", &colors.background)
        .replace("{{theme_accent}}", &colors.accent)
        .replace("{{theme_surface}}", &colors.surface)
        .replace("{{theme_error}}", &colors.error)
        .replace("{{theme_success}}", &colors.success)
        .replace("{{theme_warning}}", &colors.warning)
        .replace("{{theme_info}}", info_color)
        .replace("{{theme_muted}}", &colors.muted)
}

/// Patch the [palettes.hypr-theme] section in existing starship.toml content.
///
/// If the section already exists, replaces it. Otherwise appends it.
fn patch_palette_section(existing: &str, colors: &ThemeColors) -> String {
    let palette_section = generate_palette_section(colors);

    // Check if [palettes.hypr-theme] already exists
    if let Some(start) = existing.find("[palettes.hypr-theme]") {
        // Find the end of this section (next section or end of file)
        let after_header = start + "[palettes.hypr-theme]".len();
        let end = existing[after_header..]
            .find("\n[")
            .map(|pos| after_header + pos)
            .unwrap_or(existing.len());

        let mut result = String::with_capacity(existing.len());
        result.push_str(&existing[..start]);
        result.push_str(&palette_section);
        if end < existing.len() {
            result.push('\n');
            result.push_str(&existing[end..]);
        }
        result
    } else {
        // Append the palette section
        let mut result = existing.to_string();
        if !result.ends_with('\n') {
            result.push('\n');
        }
        result.push('\n');
        result.push_str(&palette_section);
        result
    }
}

/// Generate just the palette section content.
fn generate_palette_section(colors: &ThemeColors) -> String {
    let info_color = if colors.blue.is_empty() {
        &colors.accent
    } else {
        &colors.blue
    };

    format!(
        r#"[palettes.hypr-theme]
foreground = "{foreground}"
background = "{background}"
accent = "{accent}"
surface = "{surface}"
error = "{error}"
success = "{success}"
warning = "{warning}"
info = "{info}"
muted = "{muted}"
"#,
        foreground = colors.foreground,
        background = colors.background,
        accent = colors.accent,
        surface = colors.surface,
        error = colors.error,
        success = colors.success,
        warning = colors.warning,
        info = info_color,
        muted = colors.muted,
    )
}

/// Generate a minimal starship.toml with just the palette.
fn generate_minimal_config(colors: &ThemeColors) -> String {
    let palette_section = generate_palette_section(colors);
    format!(
        r#"# Starship Prompt — auto-generated by hypr-theme
# Theme palette is updated on theme switch.

palette = "hypr-theme"

{palette_section}
[character]
success_symbol = "[❯](bold accent)"
error_symbol = "[❯](bold error)"
"#,
        palette_section = palette_section,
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
            blue: "#7e9cd8".to_string(),
            muted: "#54546d".to_string(),
            ..Default::default()
        }
    }

    #[test]
    fn apply_creates_starship_config() {
        let tmp = tempfile::tempdir().unwrap();
        std::env::set_var("HOME", tmp.path());

        let result = apply(&sample_colors());
        assert!(result.is_ok());

        let config = tmp.path().join(".config").join("starship.toml");
        assert!(config.exists());

        let content = fs::read_to_string(&config).unwrap();
        assert!(content.contains("[palettes.hypr-theme]"));
        assert!(content.contains("accent = \"#7e9cd8\""));
        assert!(content.contains("error = \"#e82424\""));

        std::env::remove_var("HOME");
    }

    #[test]
    fn patch_palette_section_replaces_existing() {
        let existing = r#"palette = "hypr-theme"

[palettes.hypr-theme]
foreground = "#old"
background = "#old"
accent = "#old"
surface = "#old"
error = "#old"
success = "#old"
warning = "#old"
info = "#old"
muted = "#old"

[character]
success_symbol = "[❯](bold accent)"
"#;

        let result = patch_palette_section(existing, &sample_colors());
        assert!(result.contains("accent = \"#7e9cd8\""));
        assert!(!result.contains("#old"));
        assert!(result.contains("[character]"));
    }

    #[test]
    fn patch_palette_section_appends_when_missing() {
        let existing = r#"palette = "hypr-theme"

[character]
success_symbol = "[❯](bold accent)"
"#;

        let result = patch_palette_section(existing, &sample_colors());
        assert!(result.contains("[palettes.hypr-theme]"));
        assert!(result.contains("accent = \"#7e9cd8\""));
        assert!(result.contains("[character]"));
    }

    #[test]
    fn substitute_colors_replaces_all_placeholders() {
        let template = "fg={{theme_foreground}} bg={{theme_background}} accent={{theme_accent}}";
        let result = substitute_colors(template, &sample_colors());
        assert_eq!(result, "fg=#dcd7ba bg=#1f1f28 accent=#7e9cd8");
    }
}
