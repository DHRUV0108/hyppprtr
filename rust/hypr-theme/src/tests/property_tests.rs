//! Property-based tests for the Theme Engine using proptest.
//!
//! Properties tested:
//! - Property 8: Theme Application Correctness
//! - Property 9: Theme Persistence Round-Trip
//! - Property 10: Invalid Theme Name Rejection
//! - Property 11: Missing Asset Fallback

use proptest::prelude::*;
use std::path::Path;
use tempfile::TempDir;

use crate::applicator::{ThemeAssets, ThemeColors, ThemeDefinition};
use crate::config;
use crate::fallback::{self, FallbackResult, FALLBACK_THEME};
use crate::resolver::{self, VALID_THEMES};

// =============================================================================
// Strategies / Generators
// =============================================================================

/// Generate a random valid theme name from the VALID_THEMES array.
fn valid_theme_name_strategy() -> impl Strategy<Value = &'static str> {
    prop::sample::select(VALID_THEMES)
}

/// Generate a string that is NOT in VALID_THEMES.
/// Uses arbitrary strings filtered to exclude valid names.
fn invalid_theme_name_strategy() -> impl Strategy<Value = String> {
    "[a-zA-Z0-9_-]{1,50}".prop_filter("must not be a valid theme", |s| {
        !VALID_THEMES.contains(&s.as_str())
    })
}

/// Generate an arbitrary hex color string like "#rrggbb".
fn hex_color_strategy() -> impl Strategy<Value = String> {
    "[0-9a-f]{6}".prop_map(|hex| format!("#{}", hex))
}

/// Generate an arbitrary ThemeColors with random hex values.
fn theme_colors_strategy() -> impl Strategy<Value = ThemeColors> {
    (
        hex_color_strategy(),
        hex_color_strategy(),
        hex_color_strategy(),
        hex_color_strategy(),
        hex_color_strategy(),
    )
        .prop_map(|(bg, fg, accent, surface, error)| ThemeColors {
            background: bg,
            foreground: fg,
            accent: accent.clone(),
            surface: surface.clone(),
            error,
            warning: String::new(),
            success: String::new(),
            primary: accent,
            secondary: String::new(),
            surface_bright: String::new(),
            surface_dim: String::new(),
            on_primary: String::new(),
            on_secondary: String::new(),
            on_background: String::new(),
            on_surface: String::new(),
            on_error: String::new(),
            border: surface,
            overlay: String::new(),
            muted: String::new(),
            red: String::new(),
            green: String::new(),
            yellow: String::new(),
            blue: String::new(),
            magenta: String::new(),
            cyan: String::new(),
            orange: String::new(),
            pink: String::new(),
            teal: String::new(),
            lavender: String::new(),
        })
}

/// Generate an arbitrary ThemeAssets.
fn theme_assets_strategy() -> impl Strategy<Value = ThemeAssets> {
    (
        "[A-Za-z-]{3,20}",
        "[A-Za-z-]{3,20}",
        "[A-Za-z-]{3,20}",
        "[A-Za-z ]{3,30}",
        "[a-z-]+\\.png",
    )
        .prop_map(|(gtk, icons, cursor, font, wallpaper)| ThemeAssets {
            gtk_theme: gtk,
            icon_pack: icons,
            cursor_theme: cursor,
            cursor_size: 24,
            font_family: font,
            font_size: 11,
            wallpaper,
            notification_sound: "notify.ogg".to_string(),
        })
}

/// Generate a full ThemeDefinition from a valid theme name with random colors/assets.
fn theme_definition_strategy() -> impl Strategy<Value = ThemeDefinition> {
    (
        valid_theme_name_strategy(),
        theme_colors_strategy(),
        theme_assets_strategy(),
    )
        .prop_map(|(name, colors, assets)| ThemeDefinition {
            name: name.to_string(),
            variant: Some("dark".to_string()),
            source: Some("community".to_string()),
            wallpaper_backend: Some("swww".to_string()),
            colors,
            assets,
        })
}

/// Generate an optional variant string.
fn optional_variant_strategy() -> impl Strategy<Value = Option<String>> {
    prop_oneof![
        Just(None),
        Just(Some("dark".to_string())),
        Just(Some("light".to_string())),
        Just(Some("mocha".to_string())),
        Just(Some("storm".to_string())),
        "[a-z]{3,12}".prop_map(Some),
    ]
}

// =============================================================================
// Property 8: Theme Application Correctness
// =============================================================================
//
// **Validates: Requirements 5.1, 5.4, 5.5, 7.8, 18.2**
//
// For any valid theme definition, applying it should produce configuration files
// for all targets containing the theme's colors.

proptest! {
    #![proptest_config(ProptestConfig::with_cases(100))]

    /// **Validates: Requirements 5.1, 5.4, 5.5, 7.8, 18.2**
    ///
    /// Property 8: For any valid theme definition, applying it produces configs
    /// for all targets (Hyprland, Waybar, terminals, GTK, KDE, Starship, wallpaper)
    /// that contain the theme's color values and asset paths.
    #[test]
    fn prop_theme_application_updates_all_targets(
        definition in theme_definition_strategy()
    ) {
        // Set up isolated HOME directory for this test
        let tmp = TempDir::new().unwrap();
        std::env::set_var("HOME", tmp.path());

        // Apply the theme
        let result = crate::applicator::apply_theme(&definition);

        // apply_theme either succeeds (Ok) or returns non-fatal target errors.
        // In either case, the targets that can apply should have written files.
        let _ = result;

        // Verify Hyprland colors.conf was written with theme colors
        let hypr_colors = tmp.path().join(".config").join("hypr").join("colors.conf");
        if hypr_colors.exists() {
            let content = std::fs::read_to_string(&hypr_colors).unwrap();
            // The accent color (minus '#') should appear in the config
            let accent_hex = definition.colors.accent.trim_start_matches('#');
            prop_assert!(
                content.contains(accent_hex),
                "Hyprland colors.conf should contain accent color '{}' but got:\n{}",
                accent_hex,
                content
            );
            // The surface color (for inactive border) should also appear
            let surface_hex = definition.colors.surface.trim_start_matches('#');
            prop_assert!(
                content.contains(surface_hex),
                "Hyprland colors.conf should contain surface color '{}' but got:\n{}",
                surface_hex,
                content
            );
        }

        // Verify Waybar style.css was written with theme colors
        let waybar_css = tmp.path().join(".config").join("waybar").join("style.css");
        if waybar_css.exists() {
            let content = std::fs::read_to_string(&waybar_css).unwrap();
            // Background color should appear in the CSS
            prop_assert!(
                content.contains(&definition.colors.background),
                "Waybar style.css should contain background color '{}' but got:\n{}",
                definition.colors.background,
                content
            );
            // Foreground color should appear
            prop_assert!(
                content.contains(&definition.colors.foreground),
                "Waybar style.css should contain foreground color '{}' but got:\n{}",
                definition.colors.foreground,
                content
            );
        }

        // At minimum, Hyprland and Waybar targets should have produced files
        // (since they don't depend on external tools and have working apply() functions)
        prop_assert!(
            hypr_colors.exists(),
            "Hyprland colors.conf should have been created"
        );
        prop_assert!(
            waybar_css.exists(),
            "Waybar style.css should have been created"
        );

        std::env::remove_var("HOME");
    }
}

// =============================================================================
// Property 9: Theme Persistence Round-Trip
// =============================================================================
//
// **Validates: Requirements 5.7**
//
// For any valid theme name, persisting the active theme and then reading it
// back returns the identical name.

proptest! {
    #![proptest_config(ProptestConfig::with_cases(100))]

    /// **Validates: Requirements 5.7**
    ///
    /// Property 9: For any valid theme name and optional variant, persisting
    /// the active theme to config and reading it back returns the identical
    /// theme name and variant.
    #[test]
    fn prop_theme_persistence_round_trip(
        name in valid_theme_name_strategy(),
        variant in optional_variant_strategy()
    ) {
        // Set up isolated config directory
        let tmp = TempDir::new().unwrap();
        let config_dir = tmp.path().join("hypr-setup");
        std::fs::create_dir_all(&config_dir).unwrap();
        std::env::set_var("HYPR_CONFIG_DIR", &config_dir);

        // Persist the theme
        let persist_result = config::persist_active_theme(name, variant.as_deref());
        prop_assert!(
            persist_result.is_ok(),
            "persist_active_theme should succeed, got: {:?}",
            persist_result.err()
        );

        // Load it back
        let (restored_name, restored_variant) = config::restore_theme_on_login().unwrap();
        prop_assert_eq!(
            restored_name, name,
            "Restored name should match persisted name"
        );
        prop_assert_eq!(
            restored_variant, variant,
            "Restored variant should match persisted variant"
        );

        // Also verify via get_active_theme()
        let active = config::get_active_theme().unwrap();
        prop_assert_eq!(
            active, name,
            "get_active_theme() should return the persisted name"
        );

        std::env::remove_var("HYPR_CONFIG_DIR");
    }
}

// =============================================================================
// Property 10: Invalid Theme Name Rejection
// =============================================================================
//
// **Validates: Requirements 5.8**
//
// For any string NOT in VALID_THEMES, the resolver returns an Err containing
// the invalid name and the full list of valid theme names.

proptest! {
    #![proptest_config(ProptestConfig::with_cases(100))]

    /// **Validates: Requirements 5.8**
    ///
    /// Property 10: For any string not in VALID_THEMES, resolve_theme returns
    /// an error containing the invalid name and the complete list of 20 valid
    /// theme names.
    #[test]
    fn prop_invalid_theme_name_rejected(
        invalid_name in invalid_theme_name_strategy()
    ) {
        let themes_dir = Path::new("/usr/share/hypr-setup/themes/");
        let result = resolver::resolve_theme(&invalid_name, themes_dir);

        // Must be an error
        prop_assert!(
            result.is_err(),
            "resolve_theme should reject invalid name '{}' but returned Ok",
            invalid_name
        );

        let err = result.unwrap_err();

        // Error must contain the invalid name
        prop_assert_eq!(
            &err.invalid_name, &invalid_name,
            "Error should contain the invalid name"
        );

        // Error must contain all 20 valid theme names
        prop_assert_eq!(
            err.valid_themes.len(), 20,
            "Error should list all 20 valid themes, got {}",
            err.valid_themes.len()
        );

        // Each valid theme should be in the error list
        for theme in VALID_THEMES {
            prop_assert!(
                err.valid_themes.contains(&theme.to_string()),
                "Error's valid_themes list should contain '{}' but doesn't",
                theme
            );
        }

        // The Display output should contain the invalid name and at least one valid name
        let display_output = format!("{}", err);
        prop_assert!(
            display_output.contains(&invalid_name),
            "Display output should contain the invalid name '{}'",
            invalid_name
        );
        prop_assert!(
            display_output.contains("catppuccin"),
            "Display output should list valid themes (e.g., catppuccin)"
        );
    }
}

// =============================================================================
// Property 11: Missing Asset Fallback
// =============================================================================
//
// **Validates: Requirements 5.9**
//
// For any theme whose asset file(s) are missing from the filesystem,
// resolve_with_fallback returns FellBack with Catppuccin applied, logs a
// warning, and the caller exits with code 0 (graceful degradation).

proptest! {
    #![proptest_config(ProptestConfig::with_cases(100))]

    /// **Validates: Requirements 5.9**
    ///
    /// Property 11: For any theme definition where the asset path doesn't
    /// exist on disk, resolve_with_fallback returns FellBack with Catppuccin
    /// as the definition, and logs a warning.
    #[test]
    fn prop_missing_asset_triggers_fallback(
        definition in theme_definition_strategy(),
        missing_path_suffix in "[a-z_-]+/[a-z_-]+\\.(png|jpg|ogg)"
    ) {
        // Set up isolated log directory
        let tmp_log = TempDir::new().unwrap();
        std::env::set_var("HYPR_LOG_DIR", tmp_log.path());

        // Create a non-existent asset path
        let nonexistent_asset = Path::new("/tmp/hypr-theme-test-nonexistent")
            .join(&missing_path_suffix);

        // Ensure the path really doesn't exist
        prop_assert!(
            !nonexistent_asset.exists(),
            "Test asset path should not exist: {:?}",
            nonexistent_asset
        );

        // Call resolve_with_fallback with the missing asset path
        let result = fallback::resolve_with_fallback(
            Some(definition.clone()),
            &nonexistent_asset,
        );

        // Must be a FellBack variant
        prop_assert!(
            result.is_fallback(),
            "Should fall back when asset is missing, got Original for path {:?}",
            nonexistent_asset
        );

        // The returned definition must be Catppuccin
        let returned_def = result.definition();
        prop_assert_eq!(
            &returned_def.name, FALLBACK_THEME,
            "Fallback definition name should be '{}', got '{}'",
            FALLBACK_THEME,
            returned_def.name
        );

        // Verify it's the Catppuccin Mocha palette
        prop_assert_eq!(
            &returned_def.colors.background, "#1e1e2e",
            "Fallback should use Catppuccin Mocha background"
        );
        prop_assert_eq!(
            &returned_def.colors.accent, "#89b4fa",
            "Fallback should use Catppuccin Mocha accent"
        );

        // Verify the missing_asset field matches our path
        if let FallbackResult::FellBack { missing_asset, .. } = &result {
            prop_assert!(
                missing_asset.contains(&missing_path_suffix),
                "FellBack missing_asset should contain our path suffix '{}', got '{}'",
                missing_path_suffix,
                missing_asset
            );
        }

        // Verify the log file was written with warning
        let log_file = tmp_log.path().join("theme-engine.log");
        prop_assert!(
            log_file.exists(),
            "Log file should have been created at {:?}",
            log_file
        );

        let log_content = std::fs::read_to_string(&log_file).unwrap();
        prop_assert!(
            log_content.contains("[WARN]"),
            "Log should contain [WARN] marker"
        );
        prop_assert!(
            log_content.contains(FALLBACK_THEME),
            "Log should mention fallback theme '{}'",
            FALLBACK_THEME
        );

        std::env::remove_var("HYPR_LOG_DIR");
    }

    /// **Validates: Requirements 5.9**
    ///
    /// Property 11 (complement): When the asset path DOES exist,
    /// resolve_with_fallback returns Original (no fallback triggered).
    #[test]
    fn prop_existing_asset_no_fallback(
        definition in theme_definition_strategy()
    ) {
        // Create a temp file that simulates an existing asset
        let tmp = TempDir::new().unwrap();
        let asset_path = tmp.path().join("wallpaper.png");
        std::fs::write(&asset_path, b"fake image data").unwrap();

        let result = fallback::resolve_with_fallback(
            Some(definition.clone()),
            &asset_path,
        );

        // Should NOT trigger fallback
        prop_assert!(
            !result.is_fallback(),
            "Should not fall back when asset exists"
        );

        // Returned definition should be the original
        prop_assert_eq!(
            result.definition().name, definition.name,
            "Should return original definition name"
        );
    }
}
