use std::path::Path;

use serde::Deserialize;

use crate::targets;

/// Represents a loaded theme definition with colors and asset references.
/// Parsed from a theme.toml file using serde.
#[derive(Debug, Clone, PartialEq)]
pub struct ThemeDefinition {
    pub name: String,
    pub variant: Option<String>,
    pub source: Option<String>,
    pub wallpaper_backend: Option<String>,
    pub colors: ThemeColors,
    pub assets: ThemeAssets,
}

/// Color palette for a theme — maps to [colors] in theme.toml.
#[derive(Debug, Clone, Default, Deserialize, PartialEq)]
pub struct ThemeColors {
    pub background: String,
    pub foreground: String,
    pub accent: String,
    pub surface: String,
    pub error: String,
    #[serde(default)]
    pub warning: String,
    #[serde(default)]
    pub success: String,
    #[serde(default)]
    pub primary: String,
    #[serde(default)]
    pub secondary: String,
    #[serde(default)]
    pub surface_bright: String,
    #[serde(default)]
    pub surface_dim: String,
    #[serde(default)]
    pub on_primary: String,
    #[serde(default)]
    pub on_secondary: String,
    #[serde(default)]
    pub on_background: String,
    #[serde(default)]
    pub on_surface: String,
    #[serde(default)]
    pub on_error: String,
    #[serde(default)]
    pub border: String,
    #[serde(default)]
    pub overlay: String,
    #[serde(default)]
    pub muted: String,
    #[serde(default)]
    pub red: String,
    #[serde(default)]
    pub green: String,
    #[serde(default)]
    pub yellow: String,
    #[serde(default)]
    pub blue: String,
    #[serde(default)]
    pub magenta: String,
    #[serde(default)]
    pub cyan: String,
    #[serde(default)]
    pub orange: String,
    #[serde(default)]
    pub pink: String,
    #[serde(default)]
    pub teal: String,
    #[serde(default)]
    pub lavender: String,
}

/// Asset references for a theme — maps to [assets] in theme.toml.
#[derive(Debug, Clone, Default, Deserialize, PartialEq)]
pub struct ThemeAssets {
    pub gtk_theme: String,
    pub icon_pack: String,
    pub cursor_theme: String,
    #[serde(default = "default_cursor_size")]
    pub cursor_size: u32,
    pub font_family: String,
    #[serde(default = "default_font_size")]
    pub font_size: u32,
    pub wallpaper: String,
    #[serde(default)]
    pub notification_sound: String,
}

fn default_cursor_size() -> u32 {
    24
}

fn default_font_size() -> u32 {
    11
}

/// Raw TOML structure for deserializing theme.toml files.
#[derive(Debug, Deserialize)]
struct ThemeToml {
    meta: ThemeMetaToml,
    colors: ThemeColors,
    assets: ThemeAssets,
}

#[derive(Debug, Deserialize)]
struct ThemeMetaToml {
    name: String,
    #[serde(default)]
    variant: Option<String>,
    #[serde(default)]
    source: Option<String>,
    #[serde(default)]
    wallpaper_backend: Option<String>,
}

/// Errors that can occur during theme application.
#[derive(Debug)]
pub enum ApplyError {
    /// A target failed to apply.
    TargetFailed { target: String, reason: String },
    /// Theme definition file could not be read.
    DefinitionNotFound(String),
    /// Theme definition file has invalid TOML.
    ParseError(String),
    /// Asset file is missing (triggers fallback).
    AssetMissing(String),
}

impl std::fmt::Display for ApplyError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            ApplyError::TargetFailed { target, reason } => {
                write!(f, "Target '{}' failed: {}", target, reason)
            }
            ApplyError::DefinitionNotFound(path) => {
                write!(f, "Theme definition not found: {}", path)
            }
            ApplyError::ParseError(reason) => {
                write!(f, "Failed to parse theme definition: {}", reason)
            }
            ApplyError::AssetMissing(path) => {
                write!(f, "Asset missing: {}", path)
            }
        }
    }
}

/// Apply a theme across all desktop targets.
///
/// Orchestrates calls to each target module (Hyprland, Waybar, terminals, GTK, etc.)
/// and returns errors for any target that fails. Non-fatal target failures are collected
/// but do not prevent other targets from being applied.
pub fn apply_theme(definition: &ThemeDefinition) -> Result<(), Vec<ApplyError>> {
    let mut errors: Vec<ApplyError> = Vec::new();

    // Apply to each target; collect errors but continue (continue-on-failure)
    if let Err(e) = targets::hyprland::apply(&definition.colors) {
        errors.push(ApplyError::TargetFailed {
            target: "hyprland".to_string(),
            reason: e,
        });
    }

    if let Err(e) = targets::waybar::apply(&definition.colors) {
        errors.push(ApplyError::TargetFailed {
            target: "waybar".to_string(),
            reason: e,
        });
    }

    if let Err(e) = targets::terminals::apply(&definition.colors) {
        errors.push(ApplyError::TargetFailed {
            target: "terminals".to_string(),
            reason: e,
        });
    }

    if let Err(e) = targets::gtk::apply(&definition.colors, &definition.assets) {
        errors.push(ApplyError::TargetFailed {
            target: "gtk".to_string(),
            reason: e,
        });
    }

    if let Err(e) = targets::kde::apply(&definition.colors, &definition.assets) {
        // KDE sync failure is non-fatal per design
        eprintln!("Warning: KDE sync failed: {}", e);
        errors.push(ApplyError::TargetFailed {
            target: "kde".to_string(),
            reason: e,
        });
    }

    if let Err(e) = targets::starship::apply(&definition.colors) {
        errors.push(ApplyError::TargetFailed {
            target: "starship".to_string(),
            reason: e,
        });
    }

    if let Err(e) = targets::wallpaper::apply(&definition.assets) {
        errors.push(ApplyError::TargetFailed {
            target: "wallpaper".to_string(),
            reason: e,
        });
    }

    if errors.is_empty() {
        Ok(())
    } else {
        Err(errors)
    }
}

/// Load a theme definition from a TOML file.
///
/// Reads and parses the theme.toml at the given path into a ThemeDefinition.
pub fn load_definition(path: &Path) -> Result<ThemeDefinition, ApplyError> {
    if !path.exists() {
        return Err(ApplyError::DefinitionNotFound(path.display().to_string()));
    }

    let content = std::fs::read_to_string(path)
        .map_err(|e| ApplyError::DefinitionNotFound(format!("{}: {}", path.display(), e)))?;

    let theme_toml: ThemeToml =
        toml::from_str(&content).map_err(|e| ApplyError::ParseError(e.to_string()))?;

    Ok(ThemeDefinition {
        name: theme_toml.meta.name,
        variant: theme_toml.meta.variant,
        source: theme_toml.meta.source,
        wallpaper_backend: theme_toml.meta.wallpaper_backend,
        colors: theme_toml.colors,
        assets: theme_toml.assets,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;
    use tempfile::NamedTempFile;

    #[test]
    fn load_definition_parses_valid_toml() {
        let toml_content = r#"
[meta]
name = "test-theme"
variant = "dark"
source = "community"
wallpaper_backend = "swww"

[colors]
background = "#1e1e2e"
foreground = "#cdd6f4"
accent = "#89b4fa"
surface = "#313244"
error = "#f38ba8"

[assets]
gtk_theme = "Test-Theme-Dark"
icon_pack = "Papirus-Dark"
cursor_theme = "Test-Cursors"
cursor_size = 24
font_family = "JetBrains Mono"
font_size = 11
wallpaper = "test.png"
notification_sound = "test.ogg"
"#;

        let mut file = NamedTempFile::new().unwrap();
        file.write_all(toml_content.as_bytes()).unwrap();

        let def = load_definition(file.path()).unwrap();
        assert_eq!(def.name, "test-theme");
        assert_eq!(def.variant, Some("dark".to_string()));
        assert_eq!(def.colors.background, "#1e1e2e");
        assert_eq!(def.colors.accent, "#89b4fa");
        assert_eq!(def.assets.gtk_theme, "Test-Theme-Dark");
        assert_eq!(def.assets.cursor_size, 24);
    }

    #[test]
    fn load_definition_missing_file_returns_error() {
        let result = load_definition(Path::new("/nonexistent/theme.toml"));
        assert!(result.is_err());
        match result.unwrap_err() {
            ApplyError::DefinitionNotFound(_) => {}
            other => panic!("Expected DefinitionNotFound, got {:?}", other),
        }
    }

    #[test]
    fn load_definition_invalid_toml_returns_parse_error() {
        let mut file = NamedTempFile::new().unwrap();
        file.write_all(b"this is not valid toml {{{{").unwrap();

        let result = load_definition(file.path());
        assert!(result.is_err());
        match result.unwrap_err() {
            ApplyError::ParseError(_) => {}
            other => panic!("Expected ParseError, got {:?}", other),
        }
    }
}
