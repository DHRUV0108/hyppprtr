use std::fmt;
use std::path::{Path, PathBuf};

/// All valid theme names supported by the engine (10 community + 10 Material You).
pub const VALID_THEMES: &[&str] = &[
    // Community themes
    "whitesur",
    "colloid",
    "catppuccin",
    "nord",
    "dracula",
    "gruvbox",
    "tokyo-night",
    "rose-pine",
    "everforest",
    "kanagawa",
    // Material You variants
    "material-you-01",
    "material-you-02",
    "material-you-03",
    "material-you-04",
    "material-you-05",
    "material-you-06",
    "material-you-07",
    "material-you-08",
    "material-you-09",
    "material-you-10",
];

/// Default themes directory path.
pub const DEFAULT_THEMES_DIR: &str = "/usr/share/hypr-setup/themes/";

/// Path to a resolved theme definition file.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ThemePath {
    /// The validated theme name.
    pub name: String,
    /// Full path to the theme.toml file.
    pub path: PathBuf,
}

/// Error when a theme name cannot be resolved.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ResolveError {
    /// The invalid name that was provided.
    pub invalid_name: String,
    /// The list of valid theme names.
    pub valid_themes: Vec<String>,
}

impl fmt::Display for ResolveError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        writeln!(
            f,
            "Error: '{}' is not a valid theme name.",
            self.invalid_name
        )?;
        writeln!(f)?;
        writeln!(f, "Available themes:")?;
        for name in &self.valid_themes {
            writeln!(f, "  - {}", name)?;
        }
        Ok(())
    }
}

/// Resolve a theme name against the 20 valid themes.
///
/// On success, returns a `ThemePath` pointing to the theme's definition file.
/// On failure, returns a `ResolveError` containing the invalid name and the full
/// list of valid theme names.
///
/// # Arguments
/// * `name` — the theme name to resolve (case-sensitive, must match exactly)
/// * `themes_dir` — base directory where theme folders are located
pub fn resolve_theme(name: &str, themes_dir: &Path) -> Result<ThemePath, ResolveError> {
    if VALID_THEMES.contains(&name) {
        let path = themes_dir.join(name).join("theme.toml");
        Ok(ThemePath {
            name: name.to_string(),
            path,
        })
    } else {
        Err(ResolveError {
            invalid_name: name.to_string(),
            valid_themes: VALID_THEMES.iter().map(|s| s.to_string()).collect(),
        })
    }
}

/// Check whether a given theme name is valid.
pub fn is_valid_theme(name: &str) -> bool {
    VALID_THEMES.contains(&name)
}

/// Get the themes directory, using the environment override or the default path.
pub fn get_themes_dir() -> PathBuf {
    std::env::var("HYPR_THEMES_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|_| PathBuf::from(DEFAULT_THEMES_DIR))
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::path::Path;

    #[test]
    fn resolve_valid_community_theme() {
        let dir = Path::new("/usr/share/hypr-setup/themes/");
        let result = resolve_theme("catppuccin", dir);
        assert!(result.is_ok());
        let tp = result.unwrap();
        assert_eq!(tp.name, "catppuccin");
        assert_eq!(
            tp.path,
            PathBuf::from("/usr/share/hypr-setup/themes/catppuccin/theme.toml")
        );
    }

    #[test]
    fn resolve_valid_material_you_theme() {
        let dir = Path::new("/usr/share/hypr-setup/themes/");
        let result = resolve_theme("material-you-05", dir);
        assert!(result.is_ok());
        let tp = result.unwrap();
        assert_eq!(tp.name, "material-you-05");
    }

    #[test]
    fn resolve_invalid_theme_returns_error() {
        let dir = Path::new("/usr/share/hypr-setup/themes/");
        let result = resolve_theme("nonexistent", dir);
        assert!(result.is_err());
        let err = result.unwrap_err();
        assert_eq!(err.invalid_name, "nonexistent");
        assert_eq!(err.valid_themes.len(), 20);
        assert!(err.valid_themes.contains(&"catppuccin".to_string()));
    }

    #[test]
    fn valid_themes_count_is_20() {
        assert_eq!(VALID_THEMES.len(), 20);
    }

    #[test]
    fn is_valid_theme_works() {
        assert!(is_valid_theme("nord"));
        assert!(is_valid_theme("material-you-10"));
        assert!(!is_valid_theme(""));
        assert!(!is_valid_theme("solarized"));
    }

    #[test]
    fn resolve_error_display_contains_invalid_name_and_list() {
        let err = ResolveError {
            invalid_name: "badname".to_string(),
            valid_themes: vec!["catppuccin".to_string(), "nord".to_string()],
        };
        let output = format!("{}", err);
        assert!(output.contains("badname"));
        assert!(output.contains("catppuccin"));
        assert!(output.contains("nord"));
    }
}
