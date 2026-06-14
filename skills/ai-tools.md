# AI Tools

Hypr-Setup provisions a comprehensive AI development stack combining bare-metal inference, sandboxed agent frameworks, and MCP-based tool orchestration.

## Host-Installed Tools

| Tool | Purpose | Binary |
|------|---------|--------|
| Ollama | Local LLM serving (multiple models) | `ollama` |
| llm.c | Lightweight C-based inference | `llm` |
| llama2.c | Minimal llama2 inference | `llama2` |
| Kiro CLI | AI coding assistant | `kiro` |
| Claude Code | AI pair programmer | `claude` |

## Containerized Agent Frameworks

| Framework | Use Case | Container |
|-----------|----------|-----------|
| Aider | Git-aware code editing | `hypr-setup/aider:latest` |
| CrewAI | Multi-agent orchestration | `hypr-setup/crewai:latest` |
| LangGraph | Stateful agent workflows | `hypr-setup/langgraph:latest` |
| OpenHands | Autonomous dev agent | `hypr-setup/openhands:latest` |

## MCP Server (`hypr-mcp`)

Custom Rust-based Model Context Protocol server for AI tool orchestration:
- Listens on localhost Unix socket
- Bridges AI assistants with local development tools
- JSON-RPC protocol over stdio/socket
- Coordinates between Kiro CLI, Claude Code, and containerized agents

## API Key Management

Keys are stored in a GPG-encrypted pass store:

```bash
# Initialize pass store
pass init <gpg-key-id>

# Store an API key
pass insert ai/openai-key

# Retrieve a key (used by containers via read-only bind mount)
pass show ai/openai-key
```

## Key Commands

```bash
# Ollama model management
ollama list                    # List downloaded models
ollama pull llama3.1           # Download a model
ollama run llama3.1            # Interactive chat

# Launch containerized Aider
podman run --rm -it hypr-setup/aider:latest

# Check MCP server status
systemctl --user status hypr-mcp

# Monitor AI agent containers
hypr-dash                      # TUI shows agent status + inference speeds
```

## Security Model

- Host tools (Kiro, Claude Code): AppArmor + Firejail confined
- Container agents: localhost-only networking + AppArmor
- All API keys: GPG-encrypted, read-only access from containers
- No container has unrestricted network access

## Troubleshooting

- Ollama not responding: `systemctl --user restart ollama`
- Container can't access API keys: verify pass store mount at `/pass:ro`
- MCP connection failed: check socket at `$XDG_RUNTIME_DIR/hypr-mcp.sock`
- Inference slow: monitor with `hypr-dash` (tokens/sec panel)
