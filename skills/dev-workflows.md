# Development Workflows

Hypr-Setup provisions a complete development environment with language managers, container tooling, cloud CLIs, and Git configuration optimized for modern workflows.

## Language Management (mise)

```bash
# Install/switch language versions
mise use node@20              # Set Node.js version for current directory
mise use python@3.12          # Set Python version
mise use go@1.22              # Set Go version
mise use rust@stable          # Set Rust toolchain
mise use java@21              # Set Java version

# List installed versions
mise list

# Global defaults
mise use --global node@20 python@3.12 go@1.22
```

## Container Development

```bash
# Rootless Podman (primary)
podman build -t myapp .
podman run --rm -it myapp

# Docker Compose (rootless)
docker compose up -d
docker compose logs -f

# Kubernetes
kubectl get pods
k9s                           # TUI cluster manager
helm install myrelease chart/
```

## Git Configuration

- **Diff pager**: delta (syntax-highlighted diffs)
- **Commit signing**: GPG-based (auto-sign enabled)
- **SSH key**: ed25519 (generated at `~/.ssh/id_ed25519`)

```bash
# Interactive staging
lazygit

# View diffs with delta
git diff

# Sign commits (automatic)
git commit -m "message"       # GPG signature applied automatically
```

## CLI Replacements

| Legacy | Modern | Notes |
|--------|--------|-------|
| `ls` | `eza` | Icons, git status, tree view |
| `cat` | `bat` | Syntax highlighting, line numbers |
| `find` | `fd` | Faster, respects .gitignore |
| `grep` | `ripgrep (rg)` | Parallel, .gitignore aware |
| `du` | `dust` | Visual disk usage |
| `ps` | `procs` | Colored, searchable process list |
| `top` | `btop` | Beautiful system monitor |
| `diff` | `delta` | Side-by-side syntax diffs |

## Cloud & Infrastructure

```bash
# AWS
aws configure
aws s3 ls

# Supabase
supabase init
supabase start

# Terraform
terraform init
terraform plan
terraform apply

# Ansible
ansible-playbook site.yml

# GitHub Actions (local)
act                           # Run workflows locally
```

## Shell History (Atuin)

```bash
# Search history (fuzzy)
atuin search <query>

# Interactive history browser
Ctrl+R                        # Opens Atuin TUI

# Sync across machines (encrypted)
atuin sync
```

## File Navigation

```bash
# Yazi terminal file manager
yazi                          # Launch with preview panes

# Zoxide (smart cd)
z projects                    # Jump to frequently used dirs

# fzf (fuzzy finder)
Ctrl+T                        # File picker
Alt+C                         # Directory picker
```

## Troubleshooting

- mise version not activating: ensure `eval "$(mise activate zsh)"` is in `.zshrc`
- Docker permission denied: verify rootless setup with `docker context ls`
- GPG signing fails: check `gpg --list-secret-keys` and `git config user.signingkey`
- Atuin not syncing: check `atuin status` and network connectivity
