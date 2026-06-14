# Obsidian Vault (Second Brain)

Hypr-Setup provisions an Obsidian knowledge base at `~/second-brain/` with PARA folder structure, curated plugins, and a semantic linking daemon powered by a local LLM.

## Directory Structure (PARA)

```
~/second-brain/
├── Projects/          # Active projects with deadlines
├── Areas/             # Ongoing responsibilities
├── Resources/         # Reference material and bookmarks
└── Archive/           # Completed or inactive items
```

## Installed Plugins

| Plugin | Purpose |
|--------|---------|
| Homepage | Custom dashboard landing page |
| Dataview | Query notes as a database (SQL-like) |
| Templater | Dynamic templates with JavaScript |
| Projects | Kanban/table project tracking |
| Kanban | Visual board for task management |

## Semantic Linking Daemon (`hypr-semantic`)

A custom Rust daemon watches the vault for note changes and generates bidirectional links based on semantic similarity:

- Watches `~/second-brain/` for file save events
- Computes embeddings via local LLM (Ollama)
- Generates bidirectional links within 5 seconds of save
- Links are symmetric (A→B implies B→A)
- Retries LLM connection every 30 seconds if unavailable

```bash
# Check daemon status
systemctl --user status hypr-semantic

# Restart daemon
systemctl --user restart hypr-semantic

# View daemon logs
journalctl --user -u hypr-semantic -f
```

## Resource Bookmarks

The `Resources/` folder contains categorized documentation links organized by module:
- **Shell**: Zsh, Starship, Atuin, fzf docs
- **Dev**: mise, Docker, Kubernetes, Terraform docs
- **AI**: Ollama, LangGraph, CrewAI, MCP docs
- **Apps**: Obsidian, Neovim, Zed, browser docs

## Learning Paths

Structured learning documents in `Resources/` covering:
- Animation libraries (Framer Motion, GSAP, Rive, Lottie)
- Design tools (Figma, color theory, typography)
- AI frameworks (LangChain, CrewAI, AutoGen, MCP protocol)

Each learning path includes: overview, sequenced topics, and documentation links.

## Useful Dataview Queries

```dataview
TABLE file.mtime AS "Modified" FROM "Projects" SORT file.mtime DESC LIMIT 10
```

## Troubleshooting

- Semantic links not generating: check if Ollama is running (`ollama list`)
- Daemon won't start: verify vault path exists at `~/second-brain/`
- Slow link generation: check LLM inference speed in `hypr-dash`
- Plugin not loading: open Obsidian → Settings → Community Plugins → verify enabled
- Dataview queries empty: ensure notes have proper frontmatter YAML
