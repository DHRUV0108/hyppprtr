use serde::Serialize;
use std::process::Command;
use std::time::{Duration, Instant};

/// Unreachable indicator shown when container runtime is unavailable.
const UNREACHABLE_INDICATOR: &str = "⊘ unreachable";

/// AI agent container status.
#[derive(Debug, Clone, Serialize, PartialEq)]
pub enum ContainerStatus {
    Running,
    Stopped,
    Unreachable,
}

/// Information about a single AI agent container.
#[derive(Debug, Clone, Serialize)]
pub struct AgentInfo {
    pub name: String,
    pub status: ContainerStatus,
    pub image: String,
}

/// LLM inference speed measurement.
#[derive(Debug, Clone, Serialize)]
pub struct InferenceSpeed {
    pub model: String,
    pub tokens_per_second: Option<f64>,
    pub available: bool,
}

/// Full AI agents panel data, refreshed every 2 seconds.
#[derive(Debug, Clone, Serialize)]
pub struct AiAgentsStatus {
    pub containers: Vec<AgentInfo>,
    pub inference: Vec<InferenceSpeed>,
    pub runtime_available: bool,
}

/// Known AI agent container name patterns to look for.
const AGENT_PATTERNS: &[&str] = &[
    "aider",
    "crewai",
    "langgraph",
    "openhands",
    "ollama",
];

/// Query container status using podman first, then docker as fallback.
pub fn collect_agent_status() -> AiAgentsStatus {
    let containers = query_containers();
    let inference = query_inference_speed();
    let runtime_available = !containers.is_empty()
        || containers.iter().any(|c| c.status != ContainerStatus::Unreachable);

    AiAgentsStatus {
        containers,
        inference,
        runtime_available,
    }
}

/// Query running containers via podman or docker.
fn query_containers() -> Vec<AgentInfo> {
    // Try podman first
    if let Some(agents) = query_runtime("podman") {
        return agents;
    }

    // Fallback to docker
    if let Some(agents) = query_runtime("docker") {
        return agents;
    }

    // Neither runtime available
    vec![AgentInfo {
        name: UNREACHABLE_INDICATOR.to_string(),
        status: ContainerStatus::Unreachable,
        image: String::new(),
    }]
}

/// Query a specific container runtime for AI agent containers.
fn query_runtime(runtime: &str) -> Option<Vec<AgentInfo>> {
    // Check all containers (running and stopped)
    let output = Command::new(runtime)
        .args(["ps", "-a", "--format", "{{.Names}}\\t{{.Image}}\\t{{.Status}}"])
        .output()
        .ok()?;

    if !output.status.success() {
        return None;
    }

    let stdout = String::from_utf8_lossy(&output.stdout);
    let mut agents = Vec::new();

    for line in stdout.lines() {
        let fields: Vec<&str> = line.split('\t').collect();
        if fields.len() < 3 {
            continue;
        }

        let name = fields[0].to_string();
        let image = fields[1].to_string();
        let status_str = fields[2].to_lowercase();

        // Check if this container matches known AI agent patterns
        let is_agent = AGENT_PATTERNS
            .iter()
            .any(|pattern| name.to_lowercase().contains(pattern) || image.to_lowercase().contains(pattern));

        if !is_agent {
            continue;
        }

        let status = if status_str.contains("up") {
            ContainerStatus::Running
        } else {
            ContainerStatus::Stopped
        };

        agents.push(AgentInfo {
            name,
            status,
            image,
        });
    }

    Some(agents)
}

/// Query inference endpoints for tokens/second performance.
/// Checks Ollama API at localhost:11434.
fn query_inference_speed() -> Vec<InferenceSpeed> {
    let mut speeds = Vec::new();

    // Check Ollama
    speeds.push(check_ollama_speed());

    speeds
}

/// Check Ollama inference speed by querying its API.
fn check_ollama_speed() -> InferenceSpeed {
    // Try to reach Ollama API to check model status
    let start = Instant::now();

    let output = Command::new("curl")
        .args([
            "-s",
            "--max-time", "2",
            "http://localhost:11434/api/tags",
        ])
        .output();

    match output {
        Ok(result) if result.status.success() => {
            let elapsed = start.elapsed();
            let stdout = String::from_utf8_lossy(&result.stdout);

            // Parse model name from response
            let model = extract_model_name(&stdout).unwrap_or_else(|| "ollama".to_string());

            // Estimate tokens/s from a simple generation request
            let tps = measure_ollama_tps(&model);

            InferenceSpeed {
                model,
                tokens_per_second: tps,
                available: true,
            }
        }
        _ => InferenceSpeed {
            model: "ollama".to_string(),
            tokens_per_second: None,
            available: false,
        },
    }
}

/// Extract the first model name from Ollama /api/tags response.
fn extract_model_name(json_str: &str) -> Option<String> {
    // Simple parse without pulling in a full JSON parser for this specific case
    let models_start = json_str.find("\"name\"")?;
    let after = &json_str[models_start + 7..];
    let quote_start = after.find('"')?;
    let after_quote = &after[quote_start + 1..];
    let quote_end = after_quote.find('"')?;
    Some(after_quote[..quote_end].to_string())
}

/// Measure Ollama inference speed by timing a short generation.
fn measure_ollama_tps(model: &str) -> Option<f64> {
    let start = Instant::now();

    let body = format!(
        r#"{{"model":"{}","prompt":"hi","stream":false,"options":{{"num_predict":10}}}}"#,
        model
    );

    let output = Command::new("curl")
        .args([
            "-s",
            "--max-time", "5",
            "-X", "POST",
            "http://localhost:11434/api/generate",
            "-d", &body,
        ])
        .output()
        .ok()?;

    if !output.status.success() {
        return None;
    }

    let elapsed = start.elapsed();
    let stdout = String::from_utf8_lossy(&output.stdout);

    // Try to extract eval_count and eval_duration from response
    if let (Some(eval_count), Some(eval_duration)) = (
        extract_json_number(&stdout, "eval_count"),
        extract_json_number(&stdout, "eval_duration"),
    ) {
        if eval_duration > 0.0 {
            // eval_duration is in nanoseconds
            return Some(eval_count / (eval_duration / 1_000_000_000.0));
        }
    }

    // Fallback: estimate from elapsed time assuming ~10 tokens generated
    if elapsed > Duration::from_millis(100) {
        Some(10.0 / elapsed.as_secs_f64())
    } else {
        None
    }
}

/// Extract a numeric value for a given key from a JSON string (simple parser).
fn extract_json_number(json: &str, key: &str) -> Option<f64> {
    let search = format!("\"{}\"", key);
    let start = json.find(&search)?;
    let after_key = &json[start + search.len()..];
    // Skip : and whitespace
    let colon_pos = after_key.find(':')?;
    let after_colon = after_key[colon_pos + 1..].trim_start();
    // Parse number
    let end = after_colon
        .find(|c: char| !c.is_ascii_digit() && c != '.' && c != '-')
        .unwrap_or(after_colon.len());
    after_colon[..end].parse().ok()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_extract_json_number() {
        let json = r#"{"eval_count":10,"eval_duration":500000000}"#;
        assert_eq!(extract_json_number(json, "eval_count"), Some(10.0));
        assert_eq!(extract_json_number(json, "eval_duration"), Some(500000000.0));
        assert_eq!(extract_json_number(json, "nonexistent"), None);
    }

    #[test]
    fn test_extract_model_name() {
        let json = r#"{"models":[{"name":"llama2:latest","size":3825819519}]}"#;
        assert_eq!(extract_model_name(json), Some("llama2:latest".to_string()));
    }

    #[test]
    fn test_extract_model_name_empty() {
        let json = r#"{"models":[]}"#;
        assert_eq!(extract_model_name(json), None);
    }
}
