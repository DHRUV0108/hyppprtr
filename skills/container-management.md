# Container Management

Hypr-Setup uses rootless containers exclusively for Python/Node tools, enforcing the strict language policy that keeps the host free of interpreted runtime bloat.

## Container Runtimes

- **Rootless Podman** (primary): Default container runtime, no root privileges required
- **Rootless Docker** (secondary): Available for Docker Compose workflows

## Containerized Tools

| Tool | Runtime | Network | Bind Mounts |
|------|---------|---------|-------------|
| Aider | Python | localhost-only | `~/projects` → `/workspace` (rw) |
| CrewAI | Python | localhost-only | `~/projects` → `/workspace` (rw) |
| LangGraph | Python | localhost-only | `~/projects` → `/workspace` (rw) |
| OpenHands | Python | localhost-only | `~/projects` → `/workspace` (rw) |

## Key Commands

```bash
# List running containers
podman ps

# Start a containerized AI tool
podman run --rm -it --network=slirp4netns:allow_host_loopback=true \
  -v ~/projects:/workspace:rw \
  -v ~/.password-store:/pass:ro \
  hypr-setup/aider:latest

# Build container images
podman build -t hypr-setup/aider:latest containers/aider/

# Check container networking
podman run --rm alpine ping -c1 host.containers.internal

# Inspect container security
podman inspect --format '{{.HostConfig.SecurityOpt}}' <container>
```

## Container Manifest

All containerized tools are documented in `~/.local/share/hypr-setup/containerized-tools.json` with:
- Container image name and tag
- Runtime requirement (Python/Node version)
- Network configuration (localhost-only enforcement)
- Bind mount paths and permissions
- Pass store access (read-only for API keys)

## Security Constraints

- All AI containers restricted to localhost networking
- AppArmor confinement applied to every container
- Filesystem access limited to explicitly bound directories
- API keys accessed via read-only bind mount of GPG-encrypted pass store
- No container runs as root

## Troubleshooting

- If container can't reach host services: verify `slirp4netns` networking mode
- If permission denied on bind mount: check SELinux/AppArmor context with `aa-status`
- If image build fails: check Containerfile in `containers/<tool>/Containerfile`
- Verify rootless setup: `podman info --format '{{.Host.Security.Rootless}}'`
