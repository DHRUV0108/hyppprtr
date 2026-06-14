//! Filesystem watcher for the Obsidian vault.
//!
//! Uses the `notify` crate to watch `~/second-brain/` for `.md` file
//! create and modify events. Detected changes are sent to the processing
//! pipeline via a tokio channel.

use notify::{Config, Event, EventKind, RecommendedWatcher, RecursiveMode, Watcher};
use std::path::{Path, PathBuf};
use tokio::sync::mpsc;
use tracing::{debug, error, info, warn};

/// Events emitted by the vault watcher.
#[derive(Debug, Clone)]
pub struct NoteChangeEvent {
    /// Absolute path to the changed markdown file.
    pub path: PathBuf,
}

/// Start watching the Obsidian vault directory for markdown file changes.
///
/// Returns a receiver that yields `NoteChangeEvent` items whenever a `.md`
/// file is created or modified within the vault.
pub async fn watch_vault(
    vault_path: PathBuf,
) -> anyhow::Result<mpsc::Receiver<NoteChangeEvent>> {
    let (tx, rx) = mpsc::channel::<NoteChangeEvent>(256);

    if !vault_path.exists() {
        warn!(
            path = %vault_path.display(),
            "Vault directory does not exist yet — will watch once created"
        );
        // Attempt to create the vault directory so we can start watching
        std::fs::create_dir_all(&vault_path)?;
    }

    let vault_path_clone = vault_path.clone();

    // Spawn a blocking thread for the synchronous notify watcher
    tokio::task::spawn_blocking(move || {
        let rt = tokio::runtime::Handle::current();
        let tx = tx;

        let mut watcher = match RecommendedWatcher::new(
            move |result: Result<Event, notify::Error>| {
                match result {
                    Ok(event) => {
                        if matches!(
                            event.kind,
                            EventKind::Create(_) | EventKind::Modify(_)
                        ) {
                            for path in event.paths {
                                if is_markdown(&path) {
                                    let evt = NoteChangeEvent { path };
                                    debug!(?evt, "Detected note change");
                                    let _ = rt.block_on(tx.send(evt));
                                }
                            }
                        }
                    }
                    Err(e) => {
                        error!(error = %e, "Filesystem watcher error");
                    }
                }
            },
            Config::default(),
        ) {
            Ok(w) => w,
            Err(e) => {
                error!(error = %e, "Failed to create filesystem watcher");
                return;
            }
        };

        if let Err(e) = watcher.watch(&vault_path_clone, RecursiveMode::Recursive) {
            error!(
                error = %e,
                path = %vault_path_clone.display(),
                "Failed to start watching vault"
            );
            return;
        }

        info!(path = %vault_path_clone.display(), "Watching vault for changes");

        // Keep the watcher alive indefinitely
        loop {
            std::thread::sleep(std::time::Duration::from_secs(1));
        }
    });

    Ok(rx)
}

/// Check if a path refers to a markdown file.
fn is_markdown(path: &Path) -> bool {
    path.extension()
        .map(|ext| ext == "md")
        .unwrap_or(false)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_is_markdown() {
        assert!(is_markdown(Path::new("note.md")));
        assert!(is_markdown(Path::new("/home/user/vault/daily/2024-01-01.md")));
        assert!(!is_markdown(Path::new("image.png")));
        assert!(!is_markdown(Path::new("readme.txt")));
        assert!(!is_markdown(Path::new("noext")));
    }
}
