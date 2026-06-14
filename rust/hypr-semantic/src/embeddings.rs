//! LLM interaction for computing note embeddings.
//!
//! Connects to a local Ollama instance via HTTP API to request text
//! embeddings for note content. If the LLM is unavailable, logs a
//! warning and retries every 30 seconds (Requirement 11.9).

use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::Arc;
use tokio::sync::RwLock;
use tokio::time::{self, Duration};
use tracing::{debug, info, warn};

/// Default Ollama API base URL.
const DEFAULT_OLLAMA_URL: &str = "http://localhost:11434";

/// Default embedding model to use.
const DEFAULT_MODEL: &str = "nomic-embed-text";

/// Retry interval when LLM is unavailable (30 seconds per Req 11.9).
const RETRY_INTERVAL: Duration = Duration::from_secs(30);

/// Request payload for Ollama embeddings API.
#[derive(Debug, Serialize)]
struct EmbeddingRequest {
    model: String,
    prompt: String,
}

/// Response from Ollama embeddings API.
#[derive(Debug, Deserialize)]
struct EmbeddingResponse {
    embedding: Vec<f64>,
}

/// Manages embeddings for vault notes, communicating with a local LLM.
#[derive(Clone)]
pub struct EmbeddingService {
    client: reqwest::Client,
    base_url: String,
    model: String,
    /// Cache of note path → embedding vector.
    cache: Arc<RwLock<HashMap<PathBuf, Vec<f64>>>>,
    /// Whether the LLM is currently reachable.
    available: Arc<RwLock<bool>>,
}

impl EmbeddingService {
    /// Create a new embedding service connecting to the given Ollama URL.
    pub fn new(base_url: Option<&str>, model: Option<&str>) -> Self {
        Self {
            client: reqwest::Client::builder()
                .timeout(Duration::from_secs(30))
                .build()
                .expect("Failed to build HTTP client"),
            base_url: base_url.unwrap_or(DEFAULT_OLLAMA_URL).to_string(),
            model: model.unwrap_or(DEFAULT_MODEL).to_string(),
            cache: Arc::new(RwLock::new(HashMap::new())),
            available: Arc::new(RwLock::new(false)),
        }
    }

    /// Start a background task that checks LLM availability and retries
    /// every 30 seconds if unavailable.
    pub fn start_health_checker(&self) {
        let service = self.clone();
        tokio::spawn(async move {
            loop {
                let reachable = service.check_health().await;
                {
                    let mut avail = service.available.write().await;
                    *avail = reachable;
                }
                if reachable {
                    debug!("LLM health check: available");
                } else {
                    warn!(
                        url = %service.base_url,
                        "LLM unavailable — retrying in 30s"
                    );
                }
                time::sleep(RETRY_INTERVAL).await;
            }
        });
    }

    /// Check if the LLM API is reachable.
    async fn check_health(&self) -> bool {
        let url = format!("{}/api/tags", self.base_url);
        match self.client.get(&url).send().await {
            Ok(resp) => resp.status().is_success(),
            Err(_) => false,
        }
    }

    /// Returns whether the LLM is currently available.
    pub async fn is_available(&self) -> bool {
        *self.available.read().await
    }

    /// Compute and cache the embedding for a note at the given path.
    ///
    /// Reads the file content and sends it to the Ollama embeddings API.
    /// Returns `None` if the LLM is unavailable or the request fails.
    pub async fn compute_embedding(&self, note_path: &Path) -> Option<Vec<f64>> {
        if !self.is_available().await {
            warn!(
                path = %note_path.display(),
                "Cannot compute embedding — LLM unavailable"
            );
            return None;
        }

        let content = match tokio::fs::read_to_string(note_path).await {
            Ok(c) => c,
            Err(e) => {
                warn!(
                    path = %note_path.display(),
                    error = %e,
                    "Failed to read note file"
                );
                return None;
            }
        };

        // Truncate very long notes to first 8KB for embedding
        let prompt = if content.len() > 8192 {
            &content[..8192]
        } else {
            &content
        };

        let request = EmbeddingRequest {
            model: self.model.clone(),
            prompt: prompt.to_string(),
        };

        let url = format!("{}/api/embeddings", self.base_url);
        match self.client.post(&url).json(&request).send().await {
            Ok(resp) => {
                if !resp.status().is_success() {
                    warn!(
                        status = %resp.status(),
                        "Ollama API returned non-success status"
                    );
                    return None;
                }
                match resp.json::<EmbeddingResponse>().await {
                    Ok(embedding_resp) => {
                        let embedding = embedding_resp.embedding;
                        debug!(
                            path = %note_path.display(),
                            dim = embedding.len(),
                            "Computed embedding"
                        );
                        // Cache the embedding
                        let mut cache = self.cache.write().await;
                        cache.insert(note_path.to_path_buf(), embedding.clone());
                        Some(embedding)
                    }
                    Err(e) => {
                        warn!(error = %e, "Failed to parse embedding response");
                        None
                    }
                }
            }
            Err(e) => {
                warn!(error = %e, "Failed to reach Ollama API");
                // Mark as unavailable so health checker can pick up
                let mut avail = self.available.write().await;
                *avail = false;
                None
            }
        }
    }

    /// Get the cached embedding for a note, or compute it if not cached.
    pub async fn get_embedding(&self, note_path: &Path) -> Option<Vec<f64>> {
        // Check cache first
        {
            let cache = self.cache.read().await;
            if let Some(embedding) = cache.get(note_path) {
                return Some(embedding.clone());
            }
        }
        // Compute and cache
        self.compute_embedding(note_path).await
    }

    /// Get all cached embeddings (path → vector).
    pub async fn get_all_embeddings(&self) -> HashMap<PathBuf, Vec<f64>> {
        self.cache.read().await.clone()
    }

    /// Remove a cached embedding (e.g., when a note is deleted).
    pub async fn invalidate(&self, note_path: &Path) {
        let mut cache = self.cache.write().await;
        cache.remove(note_path);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_default_config() {
        let svc = EmbeddingService::new(None, None);
        assert_eq!(svc.base_url, DEFAULT_OLLAMA_URL);
        assert_eq!(svc.model, DEFAULT_MODEL);
    }

    #[test]
    fn test_custom_config() {
        let svc = EmbeddingService::new(
            Some("http://localhost:9999"),
            Some("all-minilm"),
        );
        assert_eq!(svc.base_url, "http://localhost:9999");
        assert_eq!(svc.model, "all-minilm");
    }

    #[tokio::test]
    async fn test_initially_unavailable() {
        let svc = EmbeddingService::new(None, None);
        assert!(!svc.is_available().await);
    }
}
