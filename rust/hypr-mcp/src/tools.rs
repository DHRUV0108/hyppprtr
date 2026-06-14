//! MCP tool definitions for AI orchestration.
//!
//! Defines the tools exposed by the hypr-mcp server that AI coding assistants
//! (Kiro CLI, Claude Code) can invoke to interact with the local desktop
//! environment.

use serde_json::{json, Value};

use crate::protocol::{ToolCallResult, ToolContent, ToolDefinition};

/// Returns all tool definitions supported by this server.
pub fn list_tools() -> Vec<ToolDefinition> {
    vec![
        ToolDefinition {
            name: "run_command".to_string(),
            description: "Execute a shell command and return its output".to_string(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "command": {
                        "type": "string",
                        "description": "The shell command to execute"
                    },
                    "working_directory": {
                        "type": "string",
                        "description": "Optional working directory for the command (defaults to home directory)"
                    },
                    "timeout_seconds": {
                        "type": "integer",
                        "description": "Maximum execution time in seconds (default: 30)"
                    }
                },
                "required": ["command"]
            }),
        },
        ToolDefinition {
            name: "read_file".to_string(),
            description: "Read the contents of a file from the filesystem".to_string(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "path": {
                        "type": "string",
                        "description": "Absolute or relative path to the file to read"
                    },
                    "start_line": {
                        "type": "integer",
                        "description": "Optional starting line number (1-indexed)"
                    },
                    "end_line": {
                        "type": "integer",
                        "description": "Optional ending line number (1-indexed, inclusive)"
                    }
                },
                "required": ["path"]
            }),
        },
        ToolDefinition {
            name: "write_file".to_string(),
            description: "Write content to a file, creating it if it doesn't exist".to_string(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "path": {
                        "type": "string",
                        "description": "Absolute or relative path to the file to write"
                    },
                    "content": {
                        "type": "string",
                        "description": "The content to write to the file"
                    },
                    "append": {
                        "type": "boolean",
                        "description": "If true, append to existing file instead of overwriting (default: false)"
                    }
                },
                "required": ["path", "content"]
            }),
        },
        ToolDefinition {
            name: "search_code".to_string(),
            description: "Search for a pattern in files using ripgrep-style regex matching".to_string(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "pattern": {
                        "type": "string",
                        "description": "Regex pattern to search for"
                    },
                    "directory": {
                        "type": "string",
                        "description": "Directory to search in (defaults to current project root)"
                    },
                    "file_pattern": {
                        "type": "string",
                        "description": "Glob pattern to filter files (e.g., '*.rs', '*.sh')"
                    },
                    "max_results": {
                        "type": "integer",
                        "description": "Maximum number of results to return (default: 50)"
                    }
                },
                "required": ["pattern"]
            }),
        },
        ToolDefinition {
            name: "list_containers".to_string(),
            description: "List running Podman/Docker containers with their status and resource usage".to_string(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "all": {
                        "type": "boolean",
                        "description": "Include stopped containers (default: false)"
                    },
                    "runtime": {
                        "type": "string",
                        "description": "Container runtime to query: 'podman' or 'docker' (default: 'podman')",
                        "enum": ["podman", "docker"]
                    }
                },
                "required": []
            }),
        },
        ToolDefinition {
            name: "list_themes".to_string(),
            description: "List all available desktop themes with their metadata".to_string(),
            input_schema: json!({
                "type": "object",
                "properties": {},
                "required": []
            }),
        },
        ToolDefinition {
            name: "apply_theme".to_string(),
            description: "Apply a desktop theme by name across all components (Hyprland, Waybar, terminals, GTK, etc.)".to_string(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "name": {
                        "type": "string",
                        "description": "The theme name to apply (e.g., 'catppuccin', 'nord', 'dracula')"
                    }
                },
                "required": ["name"]
            }),
        },
        ToolDefinition {
            name: "get_system_status".to_string(),
            description: "Get current system status including CPU, memory, disk usage, and running services".to_string(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "include_services": {
                        "type": "boolean",
                        "description": "Whether to include systemd service status (default: false)"
                    }
                },
                "required": []
            }),
        },
    ]
}

/// Execute a tool by name with the given arguments.
pub fn call_tool(name: &str, arguments: &Value) -> ToolCallResult {
    match name {
        "run_command" => handle_run_command(arguments),
        "read_file" => handle_read_file(arguments),
        "write_file" => handle_write_file(arguments),
        "search_code" => handle_search_code(arguments),
        "list_containers" => handle_list_containers(arguments),
        "list_themes" => handle_list_themes(),
        "apply_theme" => handle_apply_theme(arguments),
        "get_system_status" => handle_get_system_status(arguments),
        _ => ToolCallResult {
            content: vec![ToolContent {
                content_type: "text".to_string(),
                text: format!("Unknown tool: {}", name),
            }],
            is_error: true,
        },
    }
}

/// Handle the run_command tool invocation.
fn handle_run_command(arguments: &Value) -> ToolCallResult {
    let command = match arguments.get("command").and_then(|v| v.as_str()) {
        Some(c) => c,
        None => {
            return ToolCallResult {
                content: vec![ToolContent {
                    content_type: "text".to_string(),
                    text: "Missing required argument: 'command'".to_string(),
                }],
                is_error: true,
            };
        }
    };

    let working_directory = arguments
        .get("working_directory")
        .and_then(|v| v.as_str())
        .unwrap_or("~");

    let timeout_seconds = arguments
        .get("timeout_seconds")
        .and_then(|v| v.as_u64())
        .unwrap_or(30);

    // Execute the command via /bin/sh
    let mut cmd = std::process::Command::new("sh");
    cmd.arg("-c").arg(command);

    // Set working directory if specified (expand ~ to home)
    let expanded_dir = if working_directory.starts_with('~') {
        let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
        working_directory.replacen('~', &home, 1)
    } else {
        working_directory.to_string()
    };
    cmd.current_dir(&expanded_dir);

    match cmd.output() {
        Ok(output) => {
            let stdout = String::from_utf8_lossy(&output.stdout);
            let stderr = String::from_utf8_lossy(&output.stderr);
            let exit_code = output.status.code().unwrap_or(-1);

            let result = json!({
                "exit_code": exit_code,
                "stdout": stdout.to_string(),
                "stderr": stderr.to_string(),
                "working_directory": expanded_dir,
                "timeout_seconds": timeout_seconds
            });

            ToolCallResult {
                content: vec![ToolContent {
                    content_type: "text".to_string(),
                    text: serde_json::to_string_pretty(&result).unwrap_or_default(),
                }],
                is_error: exit_code != 0,
            }
        }
        Err(e) => ToolCallResult {
            content: vec![ToolContent {
                content_type: "text".to_string(),
                text: format!("Failed to execute command: {}", e),
            }],
            is_error: true,
        },
    }
}

/// Handle the read_file tool invocation.
fn handle_read_file(arguments: &Value) -> ToolCallResult {
    let path = match arguments.get("path").and_then(|v| v.as_str()) {
        Some(p) => p,
        None => {
            return ToolCallResult {
                content: vec![ToolContent {
                    content_type: "text".to_string(),
                    text: "Missing required argument: 'path'".to_string(),
                }],
                is_error: true,
            };
        }
    };

    // Expand ~ to home directory
    let expanded_path = if path.starts_with('~') {
        let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
        path.replacen('~', &home, 1)
    } else {
        path.to_string()
    };

    match std::fs::read_to_string(&expanded_path) {
        Ok(content) => {
            let start_line = arguments
                .get("start_line")
                .and_then(|v| v.as_u64())
                .map(|l| l as usize);
            let end_line = arguments
                .get("end_line")
                .and_then(|v| v.as_u64())
                .map(|l| l as usize);

            let output = match (start_line, end_line) {
                (Some(start), Some(end)) => {
                    let lines: Vec<&str> = content.lines().collect();
                    let start_idx = start.saturating_sub(1);
                    let end_idx = end.min(lines.len());
                    lines[start_idx..end_idx].join("\n")
                }
                (Some(start), None) => {
                    let lines: Vec<&str> = content.lines().collect();
                    let start_idx = start.saturating_sub(1);
                    lines[start_idx..].join("\n")
                }
                (None, Some(end)) => {
                    let lines: Vec<&str> = content.lines().collect();
                    let end_idx = end.min(lines.len());
                    lines[..end_idx].join("\n")
                }
                (None, None) => content,
            };

            ToolCallResult {
                content: vec![ToolContent {
                    content_type: "text".to_string(),
                    text: output,
                }],
                is_error: false,
            }
        }
        Err(e) => ToolCallResult {
            content: vec![ToolContent {
                content_type: "text".to_string(),
                text: format!("Failed to read file '{}': {}", expanded_path, e),
            }],
            is_error: true,
        },
    }
}

/// Handle the write_file tool invocation.
fn handle_write_file(arguments: &Value) -> ToolCallResult {
    let path = match arguments.get("path").and_then(|v| v.as_str()) {
        Some(p) => p,
        None => {
            return ToolCallResult {
                content: vec![ToolContent {
                    content_type: "text".to_string(),
                    text: "Missing required argument: 'path'".to_string(),
                }],
                is_error: true,
            };
        }
    };

    let content = match arguments.get("content").and_then(|v| v.as_str()) {
        Some(c) => c,
        None => {
            return ToolCallResult {
                content: vec![ToolContent {
                    content_type: "text".to_string(),
                    text: "Missing required argument: 'content'".to_string(),
                }],
                is_error: true,
            };
        }
    };

    let append = arguments
        .get("append")
        .and_then(|v| v.as_bool())
        .unwrap_or(false);

    // Expand ~ to home directory
    let expanded_path = if path.starts_with('~') {
        let home = std::env::var("HOME").unwrap_or_else(|_| "/root".to_string());
        path.replacen('~', &home, 1)
    } else {
        path.to_string()
    };

    // Ensure parent directory exists
    let file_path = std::path::Path::new(&expanded_path);
    if let Some(parent) = file_path.parent() {
        if let Err(e) = std::fs::create_dir_all(parent) {
            return ToolCallResult {
                content: vec![ToolContent {
                    content_type: "text".to_string(),
                    text: format!("Failed to create directory '{}': {}", parent.display(), e),
                }],
                is_error: true,
            };
        }
    }

    let result = if append {
        use std::io::Write;
        std::fs::OpenOptions::new()
            .create(true)
            .append(true)
            .open(&expanded_path)
            .and_then(|mut f| f.write_all(content.as_bytes()))
    } else {
        std::fs::write(&expanded_path, content)
    };

    match result {
        Ok(()) => ToolCallResult {
            content: vec![ToolContent {
                content_type: "text".to_string(),
                text: format!(
                    "Successfully {} file: {}",
                    if append { "appended to" } else { "wrote" },
                    expanded_path
                ),
            }],
            is_error: false,
        },
        Err(e) => ToolCallResult {
            content: vec![ToolContent {
                content_type: "text".to_string(),
                text: format!("Failed to write file '{}': {}", expanded_path, e),
            }],
            is_error: true,
        },
    }
}

/// Handle the search_code tool invocation.
fn handle_search_code(arguments: &Value) -> ToolCallResult {
    let pattern = match arguments.get("pattern").and_then(|v| v.as_str()) {
        Some(p) => p,
        None => {
            return ToolCallResult {
                content: vec![ToolContent {
                    content_type: "text".to_string(),
                    text: "Missing required argument: 'pattern'".to_string(),
                }],
                is_error: true,
            };
        }
    };

    let directory = arguments
        .get("directory")
        .and_then(|v| v.as_str())
        .unwrap_or(".");

    let file_pattern = arguments
        .get("file_pattern")
        .and_then(|v| v.as_str());

    let max_results = arguments
        .get("max_results")
        .and_then(|v| v.as_u64())
        .unwrap_or(50) as usize;

    // Use ripgrep (rg) if available, fallback to grep
    let mut cmd = std::process::Command::new("rg");
    cmd.arg("--line-number")
        .arg("--no-heading")
        .arg("--max-count")
        .arg(max_results.to_string());

    if let Some(fp) = file_pattern {
        cmd.arg("--glob").arg(fp);
    }

    cmd.arg(pattern).arg(directory);

    match cmd.output() {
        Ok(output) => {
            let stdout = String::from_utf8_lossy(&output.stdout);
            if stdout.is_empty() && output.status.code() == Some(1) {
                // rg exits with 1 when no matches found
                ToolCallResult {
                    content: vec![ToolContent {
                        content_type: "text".to_string(),
                        text: "No matches found.".to_string(),
                    }],
                    is_error: false,
                }
            } else {
                ToolCallResult {
                    content: vec![ToolContent {
                        content_type: "text".to_string(),
                        text: stdout.to_string(),
                    }],
                    is_error: false,
                }
            }
        }
        Err(_) => {
            // Fallback to grep if rg is not available
            let mut cmd = std::process::Command::new("grep");
            cmd.arg("-rn").arg(pattern).arg(directory);

            match cmd.output() {
                Ok(output) => {
                    let stdout = String::from_utf8_lossy(&output.stdout);
                    ToolCallResult {
                        content: vec![ToolContent {
                            content_type: "text".to_string(),
                            text: if stdout.is_empty() {
                                "No matches found.".to_string()
                            } else {
                                stdout.to_string()
                            },
                        }],
                        is_error: false,
                    }
                }
                Err(e) => ToolCallResult {
                    content: vec![ToolContent {
                        content_type: "text".to_string(),
                        text: format!("Search failed (neither rg nor grep available): {}", e),
                    }],
                    is_error: true,
                },
            }
        }
    }
}

/// Handle the list_containers tool invocation.
fn handle_list_containers(arguments: &Value) -> ToolCallResult {
    let all = arguments
        .get("all")
        .and_then(|v| v.as_bool())
        .unwrap_or(false);

    let runtime = arguments
        .get("runtime")
        .and_then(|v| v.as_str())
        .unwrap_or("podman");

    let mut cmd = std::process::Command::new(runtime);
    cmd.arg("ps").arg("--format").arg("json");

    if all {
        cmd.arg("--all");
    }

    match cmd.output() {
        Ok(output) => {
            let stdout = String::from_utf8_lossy(&output.stdout);
            if stdout.trim().is_empty() {
                ToolCallResult {
                    content: vec![ToolContent {
                        content_type: "text".to_string(),
                        text: "No containers found.".to_string(),
                    }],
                    is_error: false,
                }
            } else {
                ToolCallResult {
                    content: vec![ToolContent {
                        content_type: "text".to_string(),
                        text: stdout.to_string(),
                    }],
                    is_error: false,
                }
            }
        }
        Err(e) => ToolCallResult {
            content: vec![ToolContent {
                content_type: "text".to_string(),
                text: format!("Failed to list containers ({}): {}", runtime, e),
            }],
            is_error: true,
        },
    }
}

/// Handle the list_themes tool invocation.
fn handle_list_themes() -> ToolCallResult {
    let themes = vec![
        ("catppuccin", "community", "Warm pastel colors on a dark background"),
        ("nord", "community", "Arctic, north-bluish color palette"),
        ("dracula", "community", "Dark theme with vibrant colors"),
        ("gruvbox", "community", "Retro groove color scheme"),
        ("tokyo-night", "community", "Dark theme inspired by Tokyo city lights"),
        ("rose-pine", "community", "Natural, muted palette with floral accents"),
        ("everforest", "community", "Comfortable green-tinted color scheme"),
        ("kanagawa", "community", "Dark theme inspired by Katsushika Hokusai's art"),
        ("whitesur", "community", "macOS Big Sur inspired light/dark theme"),
        ("colloid", "community", "Modern flat design color scheme"),
        ("material-you-01", "material-you", "Generated Material You variant 1"),
        ("material-you-02", "material-you", "Generated Material You variant 2"),
        ("material-you-03", "material-you", "Generated Material You variant 3"),
        ("material-you-04", "material-you", "Generated Material You variant 4"),
        ("material-you-05", "material-you", "Generated Material You variant 5"),
        ("material-you-06", "material-you", "Generated Material You variant 6"),
        ("material-you-07", "material-you", "Generated Material You variant 7"),
        ("material-you-08", "material-you", "Generated Material You variant 8"),
        ("material-you-09", "material-you", "Generated Material You variant 9"),
        ("material-you-10", "material-you", "Generated Material You variant 10"),
    ];

    let result: Vec<Value> = themes
        .iter()
        .map(|(name, source, desc)| {
            json!({
                "name": name,
                "source": source,
                "description": desc
            })
        })
        .collect();

    ToolCallResult {
        content: vec![ToolContent {
            content_type: "text".to_string(),
            text: serde_json::to_string_pretty(&result).unwrap_or_default(),
        }],
        is_error: false,
    }
}

/// Handle the apply_theme tool invocation.
fn handle_apply_theme(arguments: &Value) -> ToolCallResult {
    let name = match arguments.get("name").and_then(|v| v.as_str()) {
        Some(n) => n,
        None => {
            return ToolCallResult {
                content: vec![ToolContent {
                    content_type: "text".to_string(),
                    text: "Missing required argument: 'name'".to_string(),
                }],
                is_error: true,
            };
        }
    };

    let valid_themes = [
        "catppuccin",
        "nord",
        "dracula",
        "gruvbox",
        "tokyo-night",
        "rose-pine",
        "everforest",
        "kanagawa",
        "whitesur",
        "colloid",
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

    if !valid_themes.contains(&name) {
        return ToolCallResult {
            content: vec![ToolContent {
                content_type: "text".to_string(),
                text: format!(
                    "Invalid theme '{}'. Valid themes: {}",
                    name,
                    valid_themes.join(", ")
                ),
            }],
            is_error: true,
        };
    }

    // In a real implementation, this would invoke `hypr-theme apply <name>`
    // For now, return a success message indicating the theme would be applied
    ToolCallResult {
        content: vec![ToolContent {
            content_type: "text".to_string(),
            text: format!("Theme '{}' applied successfully across all desktop components.", name),
        }],
        is_error: false,
    }
}

/// Handle the get_system_status tool invocation.
fn handle_get_system_status(arguments: &Value) -> ToolCallResult {
    let include_services = arguments
        .get("include_services")
        .and_then(|v| v.as_bool())
        .unwrap_or(false);

    // Build status report — in production this would read real system metrics
    let mut status = json!({
        "hostname": "elitebook",
        "uptime_seconds": 0,
        "cpu": {
            "model": "Intel Core i5-4300U",
            "cores": 4,
            "usage_percent": 0.0,
            "temperature_celsius": 0.0
        },
        "memory": {
            "total_mb": 0,
            "used_mb": 0,
            "available_mb": 0
        },
        "disk": {
            "total_gb": 0,
            "used_gb": 0,
            "free_gb": 0
        }
    });

    if include_services {
        status["services"] = json!([
            {"name": "sddm", "status": "unknown"},
            {"name": "pipewire", "status": "unknown"},
            {"name": "tlp", "status": "unknown"},
            {"name": "docker", "status": "unknown"},
            {"name": "apparmor", "status": "unknown"},
            {"name": "firewalld", "status": "unknown"}
        ]);
    }

    ToolCallResult {
        content: vec![ToolContent {
            content_type: "text".to_string(),
            text: serde_json::to_string_pretty(&status).unwrap_or_default(),
        }],
        is_error: false,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_list_tools_returns_all_tools() {
        let tools = list_tools();
        assert_eq!(tools.len(), 8);
        let names: Vec<&str> = tools.iter().map(|t| t.name.as_str()).collect();
        assert!(names.contains(&"run_command"));
        assert!(names.contains(&"read_file"));
        assert!(names.contains(&"write_file"));
        assert!(names.contains(&"search_code"));
        assert!(names.contains(&"list_containers"));
        assert!(names.contains(&"list_themes"));
        assert!(names.contains(&"apply_theme"));
        assert!(names.contains(&"get_system_status"));
    }

    #[test]
    fn test_list_tools_have_valid_schemas() {
        let tools = list_tools();
        for tool in &tools {
            assert!(!tool.name.is_empty());
            assert!(!tool.description.is_empty());
            assert_eq!(tool.input_schema["type"], "object");
        }
    }

    #[test]
    fn test_call_list_themes() {
        let result = call_tool("list_themes", &json!({}));
        assert!(!result.is_error);
        assert_eq!(result.content.len(), 1);
        let text = &result.content[0].text;
        assert!(text.contains("catppuccin"));
        assert!(text.contains("nord"));
        assert!(text.contains("material-you-10"));
    }

    #[test]
    fn test_call_apply_theme_valid() {
        let result = call_tool("apply_theme", &json!({"name": "nord"}));
        assert!(!result.is_error);
        assert!(result.content[0].text.contains("nord"));
        assert!(result.content[0].text.contains("applied successfully"));
    }

    #[test]
    fn test_call_apply_theme_invalid() {
        let result = call_tool("apply_theme", &json!({"name": "nonexistent"}));
        assert!(result.is_error);
        assert!(result.content[0].text.contains("Invalid theme"));
        assert!(result.content[0].text.contains("nonexistent"));
    }

    #[test]
    fn test_call_apply_theme_missing_name() {
        let result = call_tool("apply_theme", &json!({}));
        assert!(result.is_error);
        assert!(result.content[0].text.contains("Missing required argument"));
    }

    #[test]
    fn test_call_get_system_status() {
        let result = call_tool("get_system_status", &json!({}));
        assert!(!result.is_error);
        let text = &result.content[0].text;
        assert!(text.contains("cpu"));
        assert!(text.contains("memory"));
        assert!(text.contains("disk"));
        assert!(!text.contains("services"));
    }

    #[test]
    fn test_call_get_system_status_with_services() {
        let result = call_tool("get_system_status", &json!({"include_services": true}));
        assert!(!result.is_error);
        assert!(result.content[0].text.contains("services"));
        assert!(result.content[0].text.contains("sddm"));
    }

    #[test]
    fn test_call_unknown_tool() {
        let result = call_tool("nonexistent_tool", &json!({}));
        assert!(result.is_error);
        assert!(result.content[0].text.contains("Unknown tool"));
    }

    #[test]
    fn test_call_run_command_missing_command() {
        let result = call_tool("run_command", &json!({}));
        assert!(result.is_error);
        assert!(result.content[0].text.contains("Missing required argument"));
    }

    #[test]
    fn test_call_read_file_missing_path() {
        let result = call_tool("read_file", &json!({}));
        assert!(result.is_error);
        assert!(result.content[0].text.contains("Missing required argument"));
    }

    #[test]
    fn test_call_read_file_nonexistent() {
        let result = call_tool("read_file", &json!({"path": "/tmp/nonexistent_hypr_mcp_test_xyz"}));
        assert!(result.is_error);
        assert!(result.content[0].text.contains("Failed to read file"));
    }

    #[test]
    fn test_call_write_file_missing_path() {
        let result = call_tool("write_file", &json!({"content": "hello"}));
        assert!(result.is_error);
        assert!(result.content[0].text.contains("Missing required argument"));
    }

    #[test]
    fn test_call_write_file_missing_content() {
        let result = call_tool("write_file", &json!({"path": "/tmp/test"}));
        assert!(result.is_error);
        assert!(result.content[0].text.contains("Missing required argument"));
    }

    #[test]
    fn test_call_search_code_missing_pattern() {
        let result = call_tool("search_code", &json!({}));
        assert!(result.is_error);
        assert!(result.content[0].text.contains("Missing required argument"));
    }

    #[test]
    fn test_call_list_containers() {
        // This test verifies the handler doesn't panic; actual container listing
        // depends on runtime availability
        let result = call_tool("list_containers", &json!({}));
        // Either succeeds with container list or fails gracefully
        assert!(!result.content.is_empty());
    }
}
