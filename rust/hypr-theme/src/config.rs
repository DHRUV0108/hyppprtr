use serde::{Deserialize, Serialize};
use std::path::PathBuf;

/// Persisted theme configuration stored at ~/.config/hypr-setup/theme.toml
#[derive(Debug, Serialize, Deserialize, Clone, PartialEq)]
pub struct ThemeConfig {
    pub active: ActiveTheme,
    pub paths: ThemePaths,
    pub fallback: FallbackConfig,
}

/// The currently active theme.
#[derive(Debug, Serialize, Deserialize, Clone, PartialEq)]
pub struct ActiveTheme {
    pub name: String,
    pub variant: Option<String>,
    pub applied_at: String,
}

/// Paths used by the theme engine.
#[derive(Debug, Serialize, Deserialize, Clone, PartialEq)]
pub struct ThemePaths {
    pub themes_dir: String,
    pub wallpapers_dir: String,
    pub matugen_cache: String,
}

/// Fallback theme configuration.
#[derive(Debug, Serialize, Deserialize, Clone, PartialEq)]
pub struct FallbackConfig {
    pub theme: String,
    pub variant: String,
}

impl Default for ThemeConfig {
    fn default() -> Self {
        Self {
            active: ActiveTheme {
                name: "catppuccin".to_string(),
                variant: Some("mocha".to_string()),
                applied_at: String::new(),
            },
            paths: ThemePaths {
                themes_dir: "/usr/share/hypr-setup/themes/".to_string(),
                wallpapers_dir: "~/Pictures/wallpapers/".to_string(),
                matugen_cache: "~/.cache/hypr-setup/matugen/".to_string(),
            },
            fallback: FallbackConfig {
                theme: "catppuccin".to_string(),
                variant: "mocha".to_string(),
            },
        }
    }
}

/// Get the path to the theme config file.
/// Respects `HYPR_CONFIG_DIR` for testing, otherwise uses `~/.config/hypr-setup/`.
pub fn config_path() -> PathBuf {
    if let Ok(dir) = std::env::var("HYPR_CONFIG_DIR") {
        return PathBuf::from(dir).join("theme.toml");
    }
    let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
    PathBuf::from(home)
        .join(".config")
        .join("hypr-setup")
        .join("theme.toml")
}

/// Load the theme configuration from disk.
/// Returns the default configuration if the file doesn't exist yet.
pub fn load_config() -> Result<ThemeConfig, String> {
    let path = config_path();
    if !path.exists() {
        return Ok(ThemeConfig::default());
    }
    let content =
        std::fs::read_to_string(&path).map_err(|e| format!("Failed to read config: {}", e))?;
    toml::from_str(&content).map_err(|e| format!("Failed to parse config: {}", e))
}

/// Save the theme configuration to disk.
/// Creates the parent directory if it doesn't exist.
pub fn save_config(config: &ThemeConfig) -> Result<(), String> {
    let path = config_path();
    if let Some(parent) = path.parent() {
        std::fs::create_dir_all(parent)
            .map_err(|e| format!("Failed to create config directory: {}", e))?;
    }
    let content = toml::to_string_pretty(config)
        .map_err(|e| format!("Failed to serialize config: {}", e))?;
    std::fs::write(&path, content).map_err(|e| format!("Failed to write config: {}", e))
}

/// Persist the active theme name, variant, and timestamp.
///
/// Updates only the `[active]` section, preserving `[paths]` and `[fallback]`.
pub fn persist_active_theme(name: &str, variant: Option<&str>) -> Result<(), String> {
    let mut config = load_config()?;
    config.active.name = name.to_string();
    config.active.variant = variant.map(|v| v.to_string());
    config.active.applied_at = chrono::Utc::now().to_rfc3339();
    save_config(&config)
}

/// Read the currently persisted active theme name.
pub fn get_active_theme() -> Result<String, String> {
    let config = load_config()?;
    Ok(config.active.name)
}

/// Restore the theme that was last persisted.
///
/// Returns the saved theme name and optional variant so the caller can re-apply
/// the theme on login. If no config file exists, returns the default (catppuccin/mocha).
pub fn restore_theme_on_login() -> Result<(String, Option<String>), String> {
    let config = load_config()?;
    Ok((config.active.name, config.active.variant))
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Helper to set up an isolated config directory for testing.
    fn with_temp_config_dir<F>(f: F)
    where
        F: FnOnce(&std::path::Path),
    {
        let tmp = tempfile::tempdir().unwrap();
        let config_dir = tmp.path().join("hypr-setup");
        std::fs::create_dir_all(&config_dir).unwrap();
        std::env::set_var("HYPR_CONFIG_DIR", &config_dir);
        f(&config_dir);
        std::env::remove_var("HYPR_CONFIG_DIR");
    }

    #[test]
    fn load_config_returns_default_when_no_file() {
        with_temp_config_dir(|_dir| {
            let config = load_config().unwrap();
            assert_eq!(config.active.name, "catppuccin");
            assert_eq!(config.active.variant, Some("mocha".to_string()));
            assert_eq!(config.fallback.theme, "catppuccin");
        });
    }

    #[test]
    fn persist_and_load_roundtrip() {
        with_temp_config_dir(|_dir| {
            persist_active_theme("nord", Some("dark")).unwrap();
            let config = load_config().unwrap();
            assert_eq!(config.active.name, "nord");
            assert_eq!(config.active.variant, Some("dark".to_string()));
            assert!(!config.active.applied_at.is_empty());
        });
    }

    #[test]
    fn get_active_theme_returns_persisted_name() {
        with_temp_config_dir(|_dir| {
            persist_active_theme("dracula", None).unwrap();
            let name = get_active_theme().unwrap();
            assert_eq!(name, "dracula");
        });
    }

    #[test]
    fn restore_theme_on_login_returns_saved_theme() {
        with_temp_config_dir(|_dir| {
            persist_active_theme("tokyo-night", Some("storm")).unwrap();
            let (name, variant) = restore_theme_on_login().unwrap();
            assert_eq!(name, "tokyo-night");
            assert_eq!(variant, Some("storm".to_string()));
        });
    }

    #[test]
    fn restore_theme_on_login_returns_default_when_no_file() {
        with_temp_config_dir(|_dir| {
            let (name, variant) = restore_theme_on_login().unwrap();
            assert_eq!(name, "catppuccin");
            assert_eq!(variant, Some("mocha".to_string()));
        });
    }

    #[test]
    fn persist_overwrites_previous_theme() {
        with_temp_config_dir(|_dir| {
            persist_active_theme("nord", None).unwrap();
            persist_active_theme("gruvbox", Some("dark")).unwrap();
            let (name, variant) = restore_theme_on_login().unwrap();
            assert_eq!(name, "gruvbox");
            assert_eq!(variant, Some("dark".to_string()));
        });
    }

    #[test]
    fn save_config_preserves_paths_and_fallback() {
        with_temp_config_dir(|_dir| {
            // Persist with defaults
            persist_active_theme("rose-pine", Some("moon")).unwrap();
            let config = load_config().unwrap();
            // Verify paths and fallback remain at defaults
            assert_eq!(config.paths.themes_dir, "/usr/share/hypr-setup/themes/");
            assert_eq!(config.paths.wallpapers_dir, "~/Pictures/wallpapers/");
            assert_eq!(config.fallback.theme, "catppuccin");
            assert_eq!(config.fallback.variant, "mocha");
        });
    }

    #[test]
    fn config_file_is_valid_toml() {
        with_temp_config_dir(|dir| {
            persist_active_theme("everforest", Some("dark")).unwrap();
            let content = std::fs::read_to_string(dir.join("theme.toml")).unwrap();
            // Should be parseable TOML
            let parsed: ThemeConfig = toml::from_str(&content).unwrap();
            assert_eq!(parsed.active.name, "everforest");
        });
    }
}
