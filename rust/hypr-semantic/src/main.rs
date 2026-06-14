//! hypr-semantic — Obsidian vault semantic linking daemon.
//!
//! Watches `~/second-brain/` for markdown file changes, computes semantic
//! embeddings via a local LLM (Ollama), and generates bidirectional
//! [[wikilinks]] between related notes. Runs as a systemd user service.
//!
//! Requirements: 11.7 (bidirectional links within 5s), 11.9 (retry LLM every 30s)

mod embeddings;
mod linker;
mod watcher;

use embeddings::EmbeddingService;
use linker::{find_related_pairs, generate_bidirectional_links};
use std::path::PathBuf;
use tokio::time::{self, Duration, Instant};
use tracing::{error, info, warn};

/// Default vault path.
fn default_vault_path() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
    PathBuf::from(home).join("second-brain")
}

/// Process a note change event: compute embedding and generate links.
async fn process_note_change(
    note_path: &PathBuf,
    embedding_service: &EmbeddingService,
    vault_path: &PathBuf,
) {
    let start = Instant::now();

    // Compute embedding for the changed note
    let _embedding = match embedding_service.compute_embedding(note_path).await {
        Some(e) => e,
        None => {
            warn!(
                path = %note_path.display(),
                "Skipping link generation — embedding unavailable"
            );
            return;
        }
    };

    // Get all cached embeddings for similarity comparison
    let all_embeddings = embedding_service.get_all_embeddings().await;
    let embeddings_vec: Vec<(PathBuf, Vec<f64>)> = all_embeddings.into_iter().collect();

    // Find related pairs above threshold
    let pairs = find_related_pairs(&embeddings_vec, None);

    // Generate bidirectional links
    if !pairs.is_empty() {
        if let Err(e) = generate_bidirectional_links(&pairs, vault_path).await {
            error!(error = %e, "Failed to generate bidirectional links");
        }
    }

    let elapsed = start.elapsed();
    info!(
        path = %note_path.display(),
        elapsed_ms = elapsed.as_millis(),
        pairs = pairs.len(),
        "Processed note change"
    );

    // Warn if we exceeded the 5s target (Req 11.7)
    if elapsed > Duration::from_secs(5) {
        warn!(
            elapsed_ms = elapsed.as_millis(),
            "Link generation exceeded 5s target"
        );
    }
}

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    // Initialize tracing subscriber for structured logging
    tracing_subscriber::fmt()
        .with_env_filter(
            tracing_subscriber::EnvFilter::from_default_env()
                .add_directive("hypr_semantic=info".parse().unwrap()),
        )
        .init();

    let vault_path = std::env::args()
        .nth(1)
        .map(PathBuf::from)
        .unwrap_or_else(default_vault_path);

    info!(path = %vault_path.display(), "Starting hypr-semantic daemon");

    // Initialize embedding service
    let ollama_url = std::env::var("OLLAMA_URL").ok();
    let model = std::env::var("EMBEDDING_MODEL").ok();
    let embedding_service = EmbeddingService::new(
        ollama_url.as_deref(),
        model.as_deref(),
    );

    // Start LLM health checker (retries every 30s per Req 11.9)
    embedding_service.start_health_checker();

    // Start filesystem watcher
    let mut rx = watcher::watch_vault(vault_path.clone()).await?;

    info!("Semantic daemon running — waiting for note changes");

    // Process events with a small debounce to avoid duplicate processing
    let mut last_processed: std::collections::HashMap<PathBuf, Instant> =
        std::collections::HashMap::new();
    let debounce_interval = Duration::from_millis(500);

    loop {
        tokio::select! {
            Some(event) = rx.recv() => {
                // Debounce: skip if we processed this file very recently
                let now = Instant::now();
                if let Some(last) = last_processed.get(&event.path) {
                    if now.duration_since(*last) < debounce_interval {
                        continue;
                    }
                }
                last_processed.insert(event.path.clone(), now);

                // Process in a spawned task to avoid blocking the event loop
                let svc = embedding_service.clone();
                let vault = vault_path.clone();
                let path = event.path.clone();
                tokio::spawn(async move {
                    process_note_change(&path, &svc, &vault).await;
                });
            }
            _ = tokio::signal::ctrl_c() => {
                info!("Received shutdown signal — exiting");
                break;
            }
        }
    }

    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_default_vault_path() {
        // Just ensure it doesn't panic and returns something sensible
        let path = default_vault_path();
        assert!(path.to_string_lossy().contains("second-brain"));
    }
}
