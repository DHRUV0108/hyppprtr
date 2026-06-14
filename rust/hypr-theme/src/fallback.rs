use std::path::{Path, PathBuf};

use crate::applicator::{ThemeAssets, ThemeColors, ThemeDefinition};

/// The default fallback theme name.
pub const FALLBACK_THEME: &str = "catppuccin";
pub const FALLBACK_VARIANT: &str = "mocha";

/// Catppuccin Mocha color palette used as fallback.
pub fn fallback_colors() -> ThemeColors {
    ThemeColors {
        background: "#1e1e2e".to_string(),
        foreground: "#cdd6f4".to_string(),
        accent: "#89b4fa".to_string(),
        surface: "#313244".to_string(),
        error: "#f38ba8".to_string(),
        ..Default::default()
    }
}

/// Default fallback assets (Catppuccin Mocha).
pub fn fallback_assets() -> ThemeAssets {
    ThemeAssets {
        gtk_theme: "Catppuccin-Mocha-Standard-Blue-Dark".to_string(),
        icon_pack: "Papirus-Dark".to_string(),
        cursor_theme: "Catppuccin-Mocha-Blue-Cursors".to_string(),
        cursor_size: 24,
        font_family: "JetBrains Mono Nerd Font".to_string(),
        font_size: 11,
        wallpaper: "catppuccin-mocha.png".to_string(),
        notification_sound: "catppuccin-notify.ogg".to_string(),
    }
}

/// Build the full fallback theme definition.
pub fn fallback_definition() -> ThemeDefinition {
    ThemeDefinition {
        name: FALLBACK_THEME.to_string(),
        variant: Some(FALLBACK_VARIANT.to_string()),
        source: Some("community".to_string()),
        wallpaper_backend: Some("swww".to_string()),
        colors: fallback_colors(),
        assets: fallback_assets(),
    }
}

/// Outcome of a fallback resolution.
#[derive(Debug, Clone, PartialEq)]
pub enum FallbackResult {
    /// The original theme was used (no fallback needed).
    Original(ThemeDefinition),
    /// Fallback was triggered due to a missing asset.
    /// The caller should exit 0 (graceful degradation).
    FellBack {
        definition: ThemeDefinition,
        missing_asset: String,
    },
}

impl FallbackResult {
    /// Get the theme definition regardless of whether fallback was used.
    pub fn definition(&self) -> &ThemeDefinition {
        match self {
            FallbackResult::Original(def) => def,
            FallbackResult::FellBack { definition, .. } => definition,
        }
    }

    /// Whether a fallback was triggered.
    pub fn is_fallback(&self) -> bool {
        matches!(self, FallbackResult::FellBack { .. })
    }
}

/// Check whether assets for a theme exist, and if not, return the fallback.
///
/// When fallback is triggered:
/// - Prints a warning to stderr
/// - Logs the warning to `~/.local/share/hypr-setup/theme-engine.log`
/// - Returns the Catppuccin fallback definition
///
/// The caller should exit with code 0 even when fallback occurs (graceful degradation).
pub fn resolve_with_fallback(
    definition: Option<ThemeDefinition>,
    asset_path: &Path,
) -> FallbackResult {
    match definition {
        Some(def) => {
            // Check a key asset exists
            if asset_path.exists() {
                FallbackResult::Original(def)
            } else {
                let missing = asset_path.display().to_string();
                eprintln!(
                    "Warning: asset missing at '{}', falling back to {}",
                    missing, FALLBACK_THEME
                );
                log_fallback_warning(asset_path);
                FallbackResult::FellBack {
                    definition: fallback_definition(),
                    missing_asset: missing,
                }
            }
        }
        None => {
            eprintln!(
                "Warning: theme definition unavailable, falling back to {}",
                FALLBACK_THEME
            );
            log_fallback_warning(Path::new("<definition-missing>"));
            FallbackResult::FellBack {
                definition: fallback_definition(),
                missing_asset: "<definition-missing>".to_string(),
            }
        }
    }
}

/// Get the path to the theme engine log file.
/// Respects `HYPR_LOG_DIR` for testing, otherwise uses `~/.local/share/hypr-setup/`.
pub fn log_path() -> PathBuf {
    if let Ok(dir) = std::env::var("HYPR_LOG_DIR") {
        return PathBuf::from(dir).join("theme-engine.log");
    }
    let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
    PathBuf::from(home)
        .join(".local")
        .join("share")
        .join("hypr-setup")
        .join("theme-engine.log")
}

/// Log a fallback warning to the theme engine log file.
///
/// Log format: `[<ISO8601>] [WARN] Asset missing: '<path>' — applied fallback theme 'catppuccin'`
pub fn log_fallback_warning(missing_asset: &Path) {
    let log_file = log_path();

    let timestamp = chrono::Utc::now().to_rfc3339();
    let message = format!(
        "[{}] [WARN] Asset missing: '{}' — applied fallback theme '{}'\n",
        timestamp,
        missing_asset.display(),
        FALLBACK_THEME
    );

    // Best-effort logging; don't fail if we can't write
    if let Some(parent) = log_file.parent() {
        let _ = std::fs::create_dir_all(parent);
    }
    let _ = std::fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(&log_file)
        .and_then(|mut f| {
            use std::io::Write;
            f.write_all(message.as_bytes())
        });
}

#[cfg(test)]
mod tests {
    use super::*;
    use tempfile::TempDir;

    /// Set up isolated log directory for testing.
    fn with_temp_log_dir<F>(f: F)
    where
        F: FnOnce(&Path),
    {
        let tmp = TempDir::new().unwrap();
        std::env::set_var("HYPR_LOG_DIR", tmp.path());
        f(tmp.path());
        std::env::remove_var("HYPR_LOG_DIR");
    }

    #[test]
    fn fallback_definition_returns_catppuccin() {
        let def = fallback_definition();
        assert_eq!(def.name, "catppuccin");
        assert_eq!(def.variant, Some("mocha".to_string()));
        assert_eq!(def.colors.background, "#1e1e2e");
        assert_eq!(def.colors.accent, "#89b4fa");
        assert_eq!(def.assets.gtk_theme, "Catppuccin-Mocha-Standard-Blue-Dark");
    }

    #[test]
    fn resolve_with_fallback_returns_original_when_asset_exists() {
        let tmp = TempDir::new().unwrap();
        let asset = tmp.path().join("wallpaper.png");
        std::fs::write(&asset, b"fake image").unwrap();

        let def = ThemeDefinition {
            name: "nord".to_string(),
            variant: Some("dark".to_string()),
            source: None,
            wallpaper_backend: None,
            colors: ThemeColors::default(),
            assets: ThemeAssets::default(),
        };

        let result = resolve_with_fallback(Some(def.clone()), &asset);
        assert!(!result.is_fallback());
        assert_eq!(result.definition().name, "nord");
    }

    #[test]
    fn resolve_with_fallback_falls_back_when_asset_missing() {
        with_temp_log_dir(|log_dir| {
            let missing = Path::new("/nonexistent/wallpaper.png");

            let def = ThemeDefinition {
                name: "nord".to_string(),
                variant: Some("dark".to_string()),
                source: None,
                wallpaper_backend: None,
                colors: ThemeColors::default(),
                assets: ThemeAssets::default(),
            };

            let result = resolve_with_fallback(Some(def), missing);
            assert!(result.is_fallback());
            assert_eq!(result.definition().name, FALLBACK_THEME);

            // Verify log was written
            let log_content =
                std::fs::read_to_string(log_dir.join("theme-engine.log")).unwrap();
            assert!(log_content.contains("WARN"));
            assert!(log_content.contains("/nonexistent/wallpaper.png"));
            assert!(log_content.contains(FALLBACK_THEME));
        });
    }

    #[test]
    fn resolve_with_fallback_falls_back_when_definition_none() {
        with_temp_log_dir(|log_dir| {
            let missing = Path::new("/some/path");
            let result = resolve_with_fallback(None, missing);
            assert!(result.is_fallback());
            assert_eq!(result.definition().name, FALLBACK_THEME);

            // Verify log was written
            let log_content =
                std::fs::read_to_string(log_dir.join("theme-engine.log")).unwrap();
            assert!(log_content.contains("WARN"));
        });
    }

    #[test]
    fn log_fallback_warning_creates_log_file() {
        with_temp_log_dir(|log_dir| {
            let missing = Path::new("/themes/nord/wallpaper.png");
            log_fallback_warning(missing);

            let log_file = log_dir.join("theme-engine.log");
            assert!(log_file.exists());

            let content = std::fs::read_to_string(&log_file).unwrap();
            assert!(content.contains("[WARN]"));
            assert!(content.contains("/themes/nord/wallpaper.png"));
            assert!(content.contains(FALLBACK_THEME));
        });
    }

    #[test]
    fn log_fallback_warning_appends_multiple_entries() {
        with_temp_log_dir(|log_dir| {
            log_fallback_warning(Path::new("/first/missing.png"));
            log_fallback_warning(Path::new("/second/missing.png"));

            let content =
                std::fs::read_to_string(log_dir.join("theme-engine.log")).unwrap();
            assert!(content.contains("/first/missing.png"));
            assert!(content.contains("/second/missing.png"));
            // Should be two lines
            let lines: Vec<&str> = content.lines().collect();
            assert_eq!(lines.len(), 2);
        });
    }

    #[test]
    fn fallback_result_definition_accessor() {
        let def = fallback_definition();
        let original = FallbackResult::Original(def.clone());
        assert_eq!(original.definition().name, "catppuccin");

        let fell_back = FallbackResult::FellBack {
            definition: def,
            missing_asset: "/some/path".to_string(),
        };
        assert_eq!(fell_back.definition().name, "catppuccin");
    }
}
