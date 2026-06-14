//! MCP JSON-RPC 2.0 protocol message types and parsing.
//!
//! Implements the Model Context Protocol message format used for
//! communication between AI coding assistants and local tools.

use serde::{Deserialize, Serialize};
use serde_json::Value;

/// JSON-RPC 2.0 version string.
pub const JSONRPC_VERSION: &str = "2.0";

/// MCP protocol version supported by this server.
pub const MCP_PROTOCOL_VERSION: &str = "2024-11-05";

/// Server information returned during initialization.
pub const SERVER_NAME: &str = "hypr-mcp";
pub const SERVER_VERSION: &str = "0.1.0";

// ─── Request Types ───────────────────────────────────────────────────────────

/// A JSON-RPC 2.0 request message.
#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct Request {
    pub jsonrpc: String,
    pub id: RequestId,
    pub method: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub params: Option<Value>,
}

/// A JSON-RPC 2.0 notification (no id, no response expected).
#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct Notification {
    pub jsonrpc: String,
    pub method: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub params: Option<Value>,
}

/// Request ID can be a number or string per JSON-RPC 2.0 spec.
#[derive(Debug, Clone, Deserialize, Serialize, PartialEq)]
#[serde(untagged)]
pub enum RequestId {
    Number(i64),
    String(String),
}

// ─── Response Types ──────────────────────────────────────────────────────────

/// A JSON-RPC 2.0 response message.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Response {
    pub jsonrpc: String,
    pub id: RequestId,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub result: Option<Value>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error: Option<RpcError>,
}

/// JSON-RPC 2.0 error object.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RpcError {
    pub code: i32,
    pub message: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub data: Option<Value>,
}

// ─── Standard JSON-RPC Error Codes ──────────────────────────────────────────

pub const PARSE_ERROR: i32 = -32700;
pub const INVALID_REQUEST: i32 = -32600;
pub const METHOD_NOT_FOUND: i32 = -32601;
pub const INVALID_PARAMS: i32 = -32602;

// ─── MCP-Specific Types ─────────────────────────────────────────────────────

/// Server capabilities returned in the initialize response.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ServerCapabilities {
    pub tools: Option<ToolsCapability>,
}

/// Indicates the server supports the tools capability.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolsCapability {
    #[serde(default, rename = "listChanged")]
    pub list_changed: bool,
}

/// Initialize result payload.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct InitializeResult {
    #[serde(rename = "protocolVersion")]
    pub protocol_version: String,
    pub capabilities: ServerCapabilities,
    #[serde(rename = "serverInfo")]
    pub server_info: ServerInfo,
}

/// Server information.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ServerInfo {
    pub name: String,
    pub version: String,
}

/// A tool definition exposed by the server.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolDefinition {
    pub name: String,
    pub description: String,
    #[serde(rename = "inputSchema")]
    pub input_schema: Value,
}

/// Result from tools/list.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolsListResult {
    pub tools: Vec<ToolDefinition>,
}

/// Parameters for tools/call.
#[derive(Debug, Clone, Deserialize)]
pub struct ToolCallParams {
    pub name: String,
    #[serde(default)]
    pub arguments: Value,
}

/// Content item returned by a tool call.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolContent {
    #[serde(rename = "type")]
    pub content_type: String,
    pub text: String,
}

/// Result from tools/call.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolCallResult {
    pub content: Vec<ToolContent>,
    #[serde(default, rename = "isError")]
    pub is_error: bool,
}

// ─── Parsing ─────────────────────────────────────────────────────────────────

/// Incoming message — either a request (has id) or a notification (no id).
#[derive(Debug, Clone)]
pub enum IncomingMessage {
    Request(Request),
    Notification(Notification),
}

/// Parse a raw JSON string into an incoming message.
pub fn parse_message(input: &str) -> Result<IncomingMessage, Response> {
    let value: Value = serde_json::from_str(input).map_err(|e| Response {
        jsonrpc: JSONRPC_VERSION.to_string(),
        id: RequestId::Number(0),
        result: None,
        error: Some(RpcError {
            code: PARSE_ERROR,
            message: format!("Parse error: {}", e),
            data: None,
        }),
    })?;

    // Check if it has an "id" field to distinguish request from notification
    if value.get("id").is_some() {
        let req: Request = serde_json::from_value(value).map_err(|e| Response {
            jsonrpc: JSONRPC_VERSION.to_string(),
            id: RequestId::Number(0),
            result: None,
            error: Some(RpcError {
                code: INVALID_REQUEST,
                message: format!("Invalid request: {}", e),
                data: None,
            }),
        })?;
        Ok(IncomingMessage::Request(req))
    } else {
        let notif: Notification = serde_json::from_value(value).map_err(|e| Response {
            jsonrpc: JSONRPC_VERSION.to_string(),
            id: RequestId::Number(0),
            result: None,
            error: Some(RpcError {
                code: INVALID_REQUEST,
                message: format!("Invalid notification: {}", e),
                data: None,
            }),
        })?;
        Ok(IncomingMessage::Notification(notif))
    }
}

/// Build a success response.
pub fn success_response(id: RequestId, result: Value) -> Response {
    Response {
        jsonrpc: JSONRPC_VERSION.to_string(),
        id,
        result: Some(result),
        error: None,
    }
}

/// Build an error response.
pub fn error_response(id: RequestId, code: i32, message: String) -> Response {
    Response {
        jsonrpc: JSONRPC_VERSION.to_string(),
        id,
        result: None,
        error: Some(RpcError {
            code,
            message,
            data: None,
        }),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_valid_request() {
        let input = r#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}"#;
        let msg = parse_message(input).unwrap();
        match msg {
            IncomingMessage::Request(req) => {
                assert_eq!(req.method, "initialize");
                assert_eq!(req.id, RequestId::Number(1));
            }
            _ => panic!("Expected Request"),
        }
    }

    #[test]
    fn test_parse_notification() {
        let input = r#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#;
        let msg = parse_message(input).unwrap();
        match msg {
            IncomingMessage::Notification(notif) => {
                assert_eq!(notif.method, "notifications/initialized");
            }
            _ => panic!("Expected Notification"),
        }
    }

    #[test]
    fn test_parse_invalid_json() {
        let input = "not json at all";
        let result = parse_message(input);
        assert!(result.is_err());
        let err_resp = result.unwrap_err();
        assert_eq!(err_resp.error.unwrap().code, PARSE_ERROR);
    }

    #[test]
    fn test_success_response_serialization() {
        let resp = success_response(
            RequestId::Number(42),
            serde_json::json!({"status": "ok"}),
        );
        let json = serde_json::to_string(&resp).unwrap();
        assert!(json.contains("\"id\":42"));
        assert!(json.contains("\"result\""));
        assert!(!json.contains("\"error\""));
    }

    #[test]
    fn test_error_response_serialization() {
        let resp = error_response(
            RequestId::String("abc".to_string()),
            METHOD_NOT_FOUND,
            "Method not found".to_string(),
        );
        let json = serde_json::to_string(&resp).unwrap();
        assert!(json.contains("\"abc\""));
        assert!(json.contains("-32601"));
        assert!(!json.contains("\"result\""));
    }
}
