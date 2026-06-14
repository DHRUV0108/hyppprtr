//! hypr-mcp — Model Context Protocol server for AI tool orchestration.
//!
//! Listens on a Unix socket and handles MCP JSON-RPC 2.0 messages,
//! exposing tools that AI coding assistants can invoke to interact
//! with the local desktop environment.

mod protocol;
mod tools;

use protocol::{
    error_response, parse_message, success_response, IncomingMessage, InitializeResult,
    Request, RequestId, Response, ServerCapabilities, ServerInfo, ToolCallParams, ToolsCapability,
    ToolsListResult, INVALID_PARAMS, MCP_PROTOCOL_VERSION, METHOD_NOT_FOUND, SERVER_NAME,
    SERVER_VERSION,
};
use serde_json::json;
use std::path::PathBuf;
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};
use tokio::net::UnixListener;

/// Default socket path for the MCP server.
fn default_socket_path() -> PathBuf {
    let runtime_dir = std::env::var("XDG_RUNTIME_DIR")
        .unwrap_or_else(|_| format!("/run/user/{}", unsafe { libc::getuid() }));
    PathBuf::from(runtime_dir).join("hypr-mcp.sock")
}

/// Handle a single JSON-RPC request and produce a response.
fn handle_request(request: Request) -> Option<Response> {
    match request.method.as_str() {
        "initialize" => {
            let result = InitializeResult {
                protocol_version: MCP_PROTOCOL_VERSION.to_string(),
                capabilities: ServerCapabilities {
                    tools: Some(ToolsCapability {
                        list_changed: false,
                    }),
                },
                server_info: ServerInfo {
                    name: SERVER_NAME.to_string(),
                    version: SERVER_VERSION.to_string(),
                },
            };
            Some(success_response(
                request.id,
                serde_json::to_value(result).unwrap(),
            ))
        }

        "tools/list" => {
            let tool_defs = tools::list_tools();
            let result = ToolsListResult { tools: tool_defs };
            Some(success_response(
                request.id,
                serde_json::to_value(result).unwrap(),
            ))
        }

        "tools/call" => {
            let params: ToolCallParams = match request.params {
                Some(ref p) => match serde_json::from_value(p.clone()) {
                    Ok(params) => params,
                    Err(e) => {
                        return Some(error_response(
                            request.id,
                            INVALID_PARAMS,
                            format!("Invalid params: {}", e),
                        ));
                    }
                },
                None => {
                    return Some(error_response(
                        request.id,
                        INVALID_PARAMS,
                        "Missing params for tools/call".to_string(),
                    ));
                }
            };

            let result = tools::call_tool(&params.name, &params.arguments);
            Some(success_response(
                request.id,
                serde_json::to_value(result).unwrap(),
            ))
        }

        _ => Some(error_response(
            request.id,
            METHOD_NOT_FOUND,
            format!("Method not found: {}", request.method),
        )),
    }
}

/// Process a single line of input (one JSON-RPC message).
fn process_message(line: &str) -> Option<String> {
    match parse_message(line) {
        Ok(IncomingMessage::Request(req)) => {
            let response = handle_request(req)?;
            Some(serde_json::to_string(&response).unwrap())
        }
        Ok(IncomingMessage::Notification(_notif)) => {
            // Notifications don't produce responses
            // (e.g., "notifications/initialized")
            None
        }
        Err(err_response) => Some(serde_json::to_string(&err_response).unwrap()),
    }
}

#[tokio::main]
async fn main() -> std::io::Result<()> {
    let socket_path = std::env::args()
        .nth(1)
        .map(PathBuf::from)
        .unwrap_or_else(default_socket_path);

    // Remove stale socket file if it exists
    if socket_path.exists() {
        std::fs::remove_file(&socket_path)?;
    }

    // Ensure parent directory exists
    if let Some(parent) = socket_path.parent() {
        std::fs::create_dir_all(parent)?;
    }

    let listener = UnixListener::bind(&socket_path)?;
    eprintln!(
        "[hypr-mcp] Listening on {}",
        socket_path.display()
    );

    loop {
        let (stream, _addr) = listener.accept().await?;
        tokio::spawn(async move {
            let (reader, mut writer) = stream.into_split();
            let mut reader = BufReader::new(reader);
            let mut line = String::new();

            loop {
                line.clear();
                match reader.read_line(&mut line).await {
                    Ok(0) => break, // Connection closed
                    Ok(_) => {
                        let trimmed = line.trim();
                        if trimmed.is_empty() {
                            continue;
                        }
                        if let Some(response) = process_message(trimmed) {
                            let mut output = response;
                            output.push('\n');
                            if writer.write_all(output.as_bytes()).await.is_err() {
                                break;
                            }
                        }
                    }
                    Err(_) => break,
                }
            }
        });
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_handle_initialize() {
        let req = Request {
            jsonrpc: "2.0".to_string(),
            id: RequestId::Number(1),
            method: "initialize".to_string(),
            params: Some(json!({})),
        };
        let resp = handle_request(req).unwrap();
        assert!(resp.error.is_none());
        let result = resp.result.unwrap();
        assert_eq!(result["protocolVersion"], MCP_PROTOCOL_VERSION);
        assert_eq!(result["serverInfo"]["name"], SERVER_NAME);
    }

    #[test]
    fn test_handle_tools_list() {
        let req = Request {
            jsonrpc: "2.0".to_string(),
            id: RequestId::Number(2),
            method: "tools/list".to_string(),
            params: None,
        };
        let resp = handle_request(req).unwrap();
        assert!(resp.error.is_none());
        let result = resp.result.unwrap();
        let tools = result["tools"].as_array().unwrap();
        assert_eq!(tools.len(), 8);
    }

    #[test]
    fn test_handle_tools_call_valid() {
        let req = Request {
            jsonrpc: "2.0".to_string(),
            id: RequestId::Number(3),
            method: "tools/call".to_string(),
            params: Some(json!({
                "name": "list_themes",
                "arguments": {}
            })),
        };
        let resp = handle_request(req).unwrap();
        assert!(resp.error.is_none());
        let result = resp.result.unwrap();
        assert!(!result["isError"].as_bool().unwrap_or(false));
    }

    #[test]
    fn test_handle_tools_call_missing_params() {
        let req = Request {
            jsonrpc: "2.0".to_string(),
            id: RequestId::Number(4),
            method: "tools/call".to_string(),
            params: None,
        };
        let resp = handle_request(req).unwrap();
        assert!(resp.error.is_some());
        assert_eq!(resp.error.unwrap().code, INVALID_PARAMS);
    }

    #[test]
    fn test_handle_unknown_method() {
        let req = Request {
            jsonrpc: "2.0".to_string(),
            id: RequestId::Number(5),
            method: "unknown/method".to_string(),
            params: None,
        };
        let resp = handle_request(req).unwrap();
        assert!(resp.error.is_some());
        assert_eq!(resp.error.unwrap().code, METHOD_NOT_FOUND);
    }

    #[test]
    fn test_process_message_notification() {
        let input = r#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#;
        let result = process_message(input);
        assert!(result.is_none());
    }

    #[test]
    fn test_process_message_request() {
        let input = r#"{"jsonrpc":"2.0","id":1,"method":"tools/list"}"#;
        let result = process_message(input);
        assert!(result.is_some());
        let resp: Response = serde_json::from_str(&result.unwrap()).unwrap();
        assert!(resp.error.is_none());
    }
}
