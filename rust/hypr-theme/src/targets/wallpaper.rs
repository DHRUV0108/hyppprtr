use std::path::PathBuf;
use std::process::Command;

use crate::applicator::ThemeAssets;

/// Default wallpaper directory.
fn wallpapers_dir() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
    PathBuf::from(home).join("Pictures").join("wallpapers")
}

/// System-level wallpapers directory (installed by hypr-setup).
fn system_wallpapers_dir() -> PathBuf {
    PathBuf::from("/usr/share/hypr-setup/wallpapers")
}

/// Apply the theme wallpaper using swww.
///
/// Triggers an animated wallpaper transition via the swww daemon to display
/// the wallpaper specified in the theme assets. Searches for the wallpaper
/// file in user and system wallpaper directories.
///
/// If swww daemon is not running, attempts to start it first.
pub fn apply(assets: &ThemeAssets) -> Result<(), String> {
    if assets.wallpaper.is_empty() {
        return Ok(()); // No wallpaper specified, skip
    }

    // Resolve the wallpaper path
    let wallpaper_path = resolve_wallpaper_path(&assets.wallpaper)?;

    // Ensure swww daemon is running
    ensure_swww_daemon();

    // Apply wallpaper with animated transition
    let output = Command::new("swww")
        .args([
            "img",
            wallpaper_path.to_str().unwrap_or(""),
            "--transition-type",
            "wipe",
            "--transition-duration",
            "1",
            "--transition-fps",
            "60",
            "--transition-angle",
            "30",
        ])
        .output()
        .map_err(|e| format!("Failed to execute swww: {}", e))?;

    if !output.status.success() {
        let stderr = String::from_utf8_lossy(&output.stderr);
        return Err(format!("swww img failed: {}", stderr.trim()));
    }

    Ok(())
}

/// Resolve the wallpaper filename to a full path.
///
/// Search order:
/// 1. Absolute path (if the wallpaper string is already a path)
/// 2. ~/Pictures/wallpapers/<filename>
/// 3. /usr/share/hypr-setup/wallpapers/<filename>
fn resolve_wallpaper_path(wallpaper: &str) -> Result<PathBuf, String> {
    // Check if it's already an absolute path
    let as_path = PathBuf::from(wallpaper);
    if as_path.is_absolute() && as_path.exists() {
        return Ok(as_path);
    }

    // Check user wallpapers directory
    let user_path = wallpapers_dir().join(wallpaper);
    if user_path.exists() {
        return Ok(user_path);
    }

    // Check system wallpapers directory
    let system_path = system_wallpapers_dir().join(wallpaper);
    if system_path.exists() {
        return Ok(system_path);
    }

    // If none found, still try the user path (swww will give a better error)
    Ok(user_path)
}

/// Ensure the swww daemon is running. Start it if not.
fn ensure_swww_daemon() {
    // Check if swww-daemon is already running by querying
    let check = Command::new("swww").arg("query").output();

    match check {
        Ok(output) if output.status.success() => {
            // Daemon is running, nothing to do
        }
        _ => {
            // Try to start the daemon
            let _ = Command::new("swww-daemon")
                .arg("--format")
                .arg("xrgb")
                .spawn();
            // Give it a moment to start
            std::thread::sleep(std::time::Duration::from_millis(200));
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn resolve_wallpaper_path_returns_user_dir_by_default() {
        let tmp = tempfile::tempdir().unwrap();
        std::env::set_var("HOME", tmp.path());

        // Create the wallpaper file in user directory
        let wp_dir = tmp.path().join("Pictures").join("wallpapers");
        std::fs::create_dir_all(&wp_dir).unwrap();
        std::fs::write(wp_dir.join("test.png"), b"fake image").unwrap();

        let result = resolve_wallpaper_path("test.png");
        assert!(result.is_ok());
        assert_eq!(result.unwrap(), wp_dir.join("test.png"));

        std::env::remove_var("HOME");
    }

    #[test]
    fn resolve_wallpaper_path_handles_absolute_path() {
        let tmp = tempfile::tempdir().unwrap();
        let wp_path = tmp.path().join("my-wallpaper.png");
        std::fs::write(&wp_path, b"fake image").unwrap();

        let result = resolve_wallpaper_path(wp_path.to_str().unwrap());
        assert!(result.is_ok());
        assert_eq!(result.unwrap(), wp_path);
    }

    #[test]
    fn resolve_wallpaper_path_falls_back_to_user_dir_when_not_found() {
        let tmp = tempfile::tempdir().unwrap();
        std::env::set_var("HOME", tmp.path());

        // Don't create the file — should still return user path as fallback
        let result = resolve_wallpaper_path("nonexistent.png");
        assert!(result.is_ok());
        let expected = tmp.path().join("Pictures").join("wallpapers").join("nonexistent.png");
        assert_eq!(result.unwrap(), expected);

        std::env::remove_var("HOME");
    }

    #[test]
    fn apply_returns_ok_for_empty_wallpaper() {
        let assets = ThemeAssets {
            wallpaper: "".to_string(),
            ..Default::default()
        };
        let result = apply(&assets);
        assert!(result.is_ok());
    }
}
