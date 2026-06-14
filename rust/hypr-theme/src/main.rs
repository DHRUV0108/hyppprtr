mod applicator;
mod config;
mod fallback;
mod resolver;
mod targets;

#[cfg(test)]
mod tests;

use std::path::PathBuf;
use std::process;

use clap::{Parser, Subcommand};

/// Hypr-Theme: Theme switching CLI for Hypr-Setup
#[derive(Parser, Debug)]
#[command(name = "hypr-theme", version, about)]
pub struct Cli {
    #[command(subcommand)]
    pub command: Commands,
}

#[derive(Subcommand, Debug)]
pub enum Commands {
    /// Apply a theme by name
    Apply {
        /// Theme name to apply
        name: String,
    },
    /// List all available themes
    List,
    /// Show the currently active theme
    Current,
    /// Restore the last active theme (used on login)
    Restore,
    /// Generate a Material You variant from a wallpaper
    Generate {
        /// Path to the wallpaper image
        wallpaper: String,
    },
}

fn main() {
    let cli = Cli::parse();

    match cli.command {
        Commands::Apply { ref name } => cmd_apply(name),
        Commands::List => cmd_list(),
        Commands::Current => cmd_current(),
        Commands::Restore => cmd_restore(),
        Commands::Generate { ref wallpaper } => cmd_generate(wallpaper),
    }
}

/// Apply a theme: resolve the name, load definition, check assets, apply (with fallback).
///
/// Exit codes:
/// - 0: success (including fallback to Catppuccin when assets missing)
/// - 1: invalid theme name
fn cmd_apply(name: &str) {
    let themes_dir = resolver::get_themes_dir();

    // Resolve the theme name (validates it's one of the 20 valid themes)
    let theme_path = match resolver::resolve_theme(name, &themes_dir) {
        Ok(tp) => tp,
        Err(err) => {
            eprint!("{}", err);
            process::exit(1);
        }
    };

    // Attempt to load the theme definition from disk
    let definition = match applicator::load_definition(&theme_path.path) {
        Ok(def) => Some(def),
        Err(_) => None,
    };

    // Determine a key asset path to verify existence
    let asset_path = determine_asset_path(&definition, &themes_dir, name);

    // Resolve with fallback: if assets missing, use Catppuccin
    let fallback_result = fallback::resolve_with_fallback(definition, &asset_path);
    let theme_def = fallback_result.definition();

    // Apply the resolved theme to all targets
    match applicator::apply_theme(theme_def) {
        Ok(()) => {}
        Err(errors) => {
            // Continue-on-failure: individual target errors are non-fatal
            for err in &errors {
                eprintln!("Warning: {}", err);
            }
        }
    }

    // Persist the actually applied theme
    let applied_name = &theme_def.name;
    let applied_variant = theme_def.variant.as_deref();
    if let Err(e) = config::persist_active_theme(applied_name, applied_variant) {
        eprintln!("Warning: failed to persist theme selection: {}", e);
    }

    if fallback_result.is_fallback() {
        // Graceful degradation: fallback applied, still exit 0
        println!(
            "Theme '{}' assets missing — applied fallback theme '{}'.",
            name,
            fallback::FALLBACK_THEME
        );
    } else {
        println!("Theme '{}' applied successfully.", applied_name);
    }

    process::exit(0);
}

/// Restore the last persisted theme on login.
///
/// Reads ~/.config/hypr-setup/theme.toml and re-applies the saved theme.
/// If no config exists, applies the default (catppuccin).
fn cmd_restore() {
    let (name, _variant) = match config::restore_theme_on_login() {
        Ok(result) => result,
        Err(e) => {
            eprintln!("Warning: could not read theme config: {}", e);
            eprintln!("Applying default theme...");
            (fallback::FALLBACK_THEME.to_string(), Some(fallback::FALLBACK_VARIANT.to_string()))
        }
    };

    println!("Restoring theme '{}'...", name);
    cmd_apply(&name);
}

/// List all 20 available theme names.
fn cmd_list() {
    println!("Available themes:");
    println!();
    println!("  Community themes:");
    for name in &resolver::VALID_THEMES[..10] {
        println!("    - {}", name);
    }
    println!();
    println!("  Material You variants:");
    for name in &resolver::VALID_THEMES[10..] {
        println!("    - {}", name);
    }
}

/// Print the currently active theme from the persisted config.
fn cmd_current() {
    match config::get_active_theme() {
        Ok(name) => {
            println!("{}", name);
        }
        Err(e) => {
            eprintln!("Error reading current theme: {}", e);
            process::exit(1);
        }
    }
}

/// Stub for generating a Material You variant via Matugen.
fn cmd_generate(wallpaper: &str) {
    println!(
        "Generating Material You theme variant from wallpaper: {}",
        wallpaper
    );
    println!("This requires Matugen to be installed.");
    println!("Run: matugen image {} --json", wallpaper);
    // TODO: Invoke Matugen and create/update a material-you-XX theme definition
}

/// Determine the key asset path to check for existence.
///
/// Uses the wallpaper path from the theme definition, or falls back to
/// checking the theme.toml file itself in the themes directory.
fn determine_asset_path(
    definition: &Option<applicator::ThemeDefinition>,
    themes_dir: &std::path::Path,
    theme_name: &str,
) -> PathBuf {
    if let Some(def) = definition {
        // Check the wallpaper asset as the key indicator
        let wallpaper = &def.assets.wallpaper;
        if !wallpaper.is_empty() {
            // Try as absolute path first, then relative to wallpapers dir
            let wp_path = PathBuf::from(wallpaper);
            if wp_path.is_absolute() {
                return wp_path;
            }
            // Relative to the configured wallpapers directory
            let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
            let wallpapers_dir = PathBuf::from(&home).join("Pictures").join("wallpapers");
            return wallpapers_dir.join(wallpaper);
        }
    }
    // Fallback: check if the theme.toml itself exists
    themes_dir.join(theme_name).join("theme.toml")
}
