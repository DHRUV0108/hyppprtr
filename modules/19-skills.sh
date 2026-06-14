#!/bin/bash
# Hypr-Setup — Module 19: Skills Library and Resource Bookmarks
# Deploys AI skill files to ~/.kiro/skills/ and populates
# ~/second-brain/Resources/ with bookmarks and learning paths.
#
# Requirements: 22.1, 22.2, 22.3, 22.4, 22.5

# Resolve project root relative to this script
MODULE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${MODULE_DIR}/.." && pwd)"

# Source shared libraries
# shellcheck source=lib/common.sh
source "${PROJECT_ROOT}/lib/common.sh"

# --- Configuration ---
SKILLS_SRC="${PROJECT_ROOT}/skills"
SKILLS_DEST="${HOME}/.kiro/skills"
SECOND_BRAIN="${HOME}/second-brain"
RESOURCES_DIR="${SECOND_BRAIN}/Resources"
LEARNING_PATHS_DIR="${RESOURCES_DIR}/learning-paths"

# --- Step 1: Deploy skill files to ~/.kiro/skills/ ---
log_info "Deploying skill files to ${SKILLS_DEST}"

mkdir -p "${SKILLS_DEST}"

skill_count=0
skill_skipped=0

if [[ -d "${SKILLS_SRC}" ]]; then
    for skill_file in "${SKILLS_SRC}"/*.md; do
        [[ -f "${skill_file}" ]] || continue

        filename="$(basename "${skill_file}")"

        # Validate file has at least 200 characters
        char_count=$(wc -c < "${skill_file}")
        if [[ "${char_count}" -lt 200 ]]; then
            log_warn "Skill file ${filename} is under 200 chars (${char_count}) — skipping"
            ((skill_skipped++))
            continue
        fi

        if cp "${skill_file}" "${SKILLS_DEST}/${filename}"; then
            ((skill_count++))
        else
            log_warn "Failed to copy skill file: ${filename} — skipping"
            ((skill_skipped++))
        fi
    done
else
    log_warn "Skills source directory not found: ${SKILLS_SRC} — skipping skill deployment"
fi

log_info "Deployed ${skill_count} skill files (${skill_skipped} skipped)"

if [[ "${skill_count}" -lt 16 ]]; then
    log_warn "Expected at least 16 skill files, deployed ${skill_count}"
fi

# --- Step 2: Populate ~/second-brain/Resources/ with bookmarks ---
log_info "Creating resource bookmarks in ${RESOURCES_DIR}"

mkdir -p "${RESOURCES_DIR}"

cat > "${RESOURCES_DIR}/bookmarks.md" << 'BOOKMARKS_EOF'
# Resource Bookmarks

A categorized collection of documentation links for tools installed by Hypr-Setup.

## Shell Tools

- [eza](https://eza.rocks/) — Modern replacement for ls
- [bat](https://github.com/sharkdp/bat) — Cat clone with syntax highlighting
- [fd](https://github.com/sharkdp/fd) — Simple, fast alternative to find
- [ripgrep](https://github.com/BurntSushi/ripgrep) — Fast recursive grep
- [fzf](https://github.com/junegunn/fzf) — Fuzzy finder for terminal
- [zoxide](https://github.com/ajeetdsouza/zoxide) — Smarter cd command
- [btop](https://github.com/aristocratos/btop) — Resource monitor
- [lazygit](https://github.com/jesseduffield/lazygit) — Terminal UI for git
- [lazydocker](https://github.com/jesseduffield/lazydocker) — Terminal UI for Docker
- [yazi](https://github.com/sxyazi/yazi) — Terminal file manager
- [dust](https://github.com/bootandy/dust) — Intuitive disk usage
- [procs](https://github.com/dalance/procs) — Modern replacement for ps
- [delta](https://github.com/dandavison/delta) — Syntax-highlighting pager for git
- [atuin](https://github.com/atuinsh/atuin) — Shell history sync
- [starship](https://starship.rs/) — Cross-shell prompt
- [Zinit](https://github.com/zdharma-continuum/zinit) — Zsh plugin manager

## Developer Tools

- [mise](https://mise.jdx.dev/) — Polyglot version manager
- [Docker](https://docs.docker.com/) — Container runtime
- [Podman](https://podman.io/) — Rootless container engine
- [kubectl](https://kubernetes.io/docs/reference/kubectl/) — Kubernetes CLI
- [k9s](https://k9scli.io/) — Kubernetes TUI
- [Helm](https://helm.sh/) — Kubernetes package manager
- [Terraform](https://developer.hashicorp.com/terraform/docs) — Infrastructure as code
- [Ansible](https://docs.ansible.com/) — Configuration management
- [Act](https://github.com/nektos/act) — Run GitHub Actions locally
- [AWS CLI](https://docs.aws.amazon.com/cli/) — AWS command line interface
- [Supabase CLI](https://supabase.com/docs/reference/cli/) — Supabase management
- [PocketBase](https://pocketbase.io/docs/) — Backend in a single binary

## AI Tools

- [Ollama](https://ollama.ai/) — Local LLM serving
- [Kiro](https://kiro.dev/) — AI coding assistant
- [Claude Code](https://docs.anthropic.com/) — AI pair programmer
- [Aider](https://aider.chat/) — Git-aware AI code editing
- [CrewAI](https://docs.crewai.com/) — Multi-agent orchestration
- [LangGraph](https://langchain-ai.github.io/langgraph/) — Stateful agent workflows
- [OpenHands](https://github.com/All-Hands-AI/OpenHands) — Autonomous dev agent
- [llm.c](https://github.com/karpathy/llm.c) — Lightweight C inference
- [llama2.c](https://github.com/karpathy/llama2.c) — Minimal llama2 inference

## Applications

- [Zen Browser](https://zen-browser.app/) — Privacy-focused browser
- [Thorium](https://thorium.rocks/) — Chromium-based browser
- [Zed](https://zed.dev/) — High-performance code editor
- [VS Code](https://code.visualstudio.com/) — Extensible code editor
- [Neovim](https://neovim.io/) — Hyperextensible Vim
- [LazyVim](https://www.lazyvim.org/) — Neovim configuration framework
- [Obsidian](https://obsidian.md/) — Knowledge base and note-taking
- [mpv](https://mpv.io/) — Media player
- [Zathura](https://pwmt.org/projects/zathura/) — Document viewer

## Desktop Environment

- [Hyprland](https://wiki.hyprland.org/) — Dynamic tiling Wayland compositor
- [Waybar](https://github.com/Alexays/Waybar) — Status bar
- [SwayNC](https://github.com/ErikReider/SwayNotificationCenter) — Notification center
- [swww](https://github.com/LGFae/swww) — Wallpaper daemon
- [kanshi](https://sr.ht/~emersion/kanshi/) — Display profile manager
- [Hyprgrass](https://github.com/horriblename/hyprgrass) — Touchscreen gestures
- [wvkbd](https://github.com/jjsullivan5196/wvkbd) — On-screen keyboard

## Security

- [AppArmor](https://apparmor.net/) — Mandatory access control
- [Firejail](https://firejail.wordpress.com/) — SUID sandbox
- [firewalld](https://firewalld.org/) — Dynamic firewall manager
BOOKMARKS_EOF

log_success "Created resource bookmarks note"

# --- Step 3: Create learning path documents ---
log_info "Creating learning path documents in ${LEARNING_PATHS_DIR}"

mkdir -p "${LEARNING_PATHS_DIR}"

# --- Animation learning path ---
cat > "${LEARNING_PATHS_DIR}/animation.md" << 'ANIMATION_EOF'
# Learning Path: Animation for Desktop Environments

An ordered guide to understanding and implementing smooth animations in Wayland compositors and desktop interfaces.

## Overview

Modern desktop environments rely on spring-based physics and carefully tuned easing curves to achieve fluid, natural-feeling motion. This path covers the theory and practical application of animation principles as applied to Hyprland and related tools.

## Topics

### 1. Animation Fundamentals
- Easing functions (linear, ease-in, ease-out, ease-in-out)
- Bezier curves and custom timing functions
- Duration and perceived responsiveness (target <300ms for UI)
- Spring physics: stiffness, damping, mass

### 2. Emil Kowalski's Animation Principles
- Natural motion and physical metaphors
- Anticipation and follow-through in UI
- Staggered entrances for grouped elements
- Momentum and gesture-driven animations
- [Emil Kowalski's blog](https://emilkowal.ski/)

### 3. Hyprland Animations
- Configuring `animations.conf` with custom bezier curves
- Window open/close/resize transitions
- Workspace switching animations
- Layer effects (blur, opacity transitions)
- [Hyprland Wiki — Animations](https://wiki.hyprland.org/Configuring/Animations/)

### 4. CSS Animations for Desktop Widgets
- Waybar transition effects
- SwayNC notification slide-in animations
- GTK CSS transitions and keyframes
- Performance considerations for composited effects

### 5. Wallpaper Transitions
- swww transition types (wipe, fade, grow, wave)
- Timing and frame rate considerations
- Multi-monitor synchronized transitions
- [swww documentation](https://github.com/LGFae/swww)

## Resources

- [The Illusion of Life — Disney Animation Principles](https://en.wikipedia.org/wiki/Twelve_basic_principles_of_animation)
- [Framer Motion documentation](https://www.framer.com/motion/) — web animation reference
- [Hyprland Animations Wiki](https://wiki.hyprland.org/Configuring/Animations/)
- [cubic-bezier.com](https://cubic-bezier.com/) — interactive bezier curve tool
ANIMATION_EOF

log_success "Created animation learning path"

# --- Design learning path ---
cat > "${LEARNING_PATHS_DIR}/design.md" << 'DESIGN_EOF'
# Learning Path: Desktop Design and Theming

An ordered guide to designing cohesive desktop themes, understanding color systems, and building polished visual environments.

## Overview

A well-designed desktop environment unifies colors, typography, iconography, and layout into a coherent visual language. This path covers the design principles behind the 20-theme system used in Hypr-Setup.

## Topics

### 1. Color Theory for UI
- HSL/HSV color models and palette construction
- Contrast ratios and accessibility (WCAG guidelines)
- Surface hierarchy (background, surface, overlay)
- Accent colors and semantic color usage (error, warning, success)

### 2. Material You Design System
- Dynamic color extraction from wallpapers (Matugen)
- Tonal palettes and color roles
- Light/dark scheme generation from a single seed color
- [Material Design 3 color system](https://m3.material.io/styles/color/overview)

### 3. Community Theme Anatomy
- Catppuccin, Nord, Dracula, Gruvbox — palette philosophy
- Mapping theme colors to desktop components
- Ensuring consistency across GTK, Qt, terminal, and bar
- [Catppuccin design docs](https://github.com/catppuccin/catppuccin)

### 4. Typography and Iconography
- Nerd Font patching and glyph coverage
- Monospace vs proportional font selection
- Icon theme consistency (Papirus, custom icon packs)
- Font rendering: hinting, antialiasing, subpixel

### 5. Layout and Spacing
- Tiling window manager gap and border conventions
- Waybar module spacing and alignment
- Notification card layout (padding, margin, radius)
- Visual rhythm and consistent spacing scales

### 6. Theme Engine Implementation
- TOML-based theme definitions
- Target-specific template rendering
- Hot-reloading and transition smoothness
- Fallback strategies for missing assets

## Resources

- [Material Design 3](https://m3.material.io/) — Google's design system
- [Catppuccin style guide](https://github.com/catppuccin/catppuccin/blob/main/docs/style-guide.md)
- [Refactoring UI](https://www.refactoringui.com/) — practical design tips
- [Typescale](https://typescale.com/) — type scale calculator
- [Coolors](https://coolors.co/) — color palette generator
DESIGN_EOF

log_success "Created design learning path"

# --- AI Frameworks learning path ---
cat > "${LEARNING_PATHS_DIR}/ai-frameworks.md" << 'AI_EOF'
# Learning Path: AI Frameworks and Agent Development

An ordered guide to understanding and building with AI agent frameworks, local inference, and MCP-based orchestration.

## Overview

This learning path covers the AI stack deployed by Hypr-Setup: from local model inference with Ollama and llm.c through multi-agent orchestration with CrewAI and LangGraph, to the custom MCP server that ties everything together.

## Topics

### 1. Local LLM Inference
- Ollama model management (pull, run, serve)
- Model quantization formats (GGUF, Q4_K_M, Q8_0)
- Hardware requirements: VRAM, RAM, CPU inference fallback
- llm.c and llama2.c: minimal C implementations for learning
- [Ollama documentation](https://ollama.ai/)

### 2. AI Coding Assistants
- Kiro CLI: workspace-aware AI coding
- Claude Code: pair programming with context
- Aider: git-aware code editing patterns
- Prompt engineering for code generation
- [Aider documentation](https://aider.chat/docs/)

### 3. Multi-Agent Orchestration
- CrewAI: role-based agent teams
- Agent, Task, Crew abstractions
- Sequential vs hierarchical execution
- Tool definition and agent-tool binding
- [CrewAI documentation](https://docs.crewai.com/)

### 4. Stateful Agent Workflows
- LangGraph: graph-based agent state machines
- Nodes, edges, and conditional routing
- Checkpointing and human-in-the-loop
- State persistence across interactions
- [LangGraph documentation](https://langchain-ai.github.io/langgraph/)

### 5. Model Context Protocol (MCP)
- JSON-RPC based tool orchestration
- Tool definitions and parameter schemas
- Server-client communication patterns
- Building custom MCP servers in Rust
- [MCP specification](https://modelcontextprotocol.io/)

### 6. Security and Sandboxing for AI
- Rootless Podman container isolation
- Localhost-only networking for agents
- API key management with pass (GPG-encrypted)
- AppArmor profiles for AI tools
- Principle of least privilege for agent workspaces

### 7. Autonomous Development Agents
- OpenHands: end-to-end autonomous coding
- Sandboxed execution environments
- Code review and verification loops
- Balancing autonomy with safety constraints
- [OpenHands documentation](https://github.com/All-Hands-AI/OpenHands)

## Resources

- [Ollama model library](https://ollama.ai/library)
- [Hugging Face model hub](https://huggingface.co/models)
- [CrewAI examples](https://github.com/joaomdmoura/crewAI-examples)
- [LangGraph tutorials](https://langchain-ai.github.io/langgraph/tutorials/)
- [MCP specification](https://modelcontextprotocol.io/)
- [Anthropic safety research](https://www.anthropic.com/research)
AI_EOF

log_success "Created AI frameworks learning path"

# --- Summary ---
log_success "Module 19 (skills) complete: ${skill_count} skills deployed, bookmarks and learning paths created"

exit 0
