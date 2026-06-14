# Security Posture

Hypr-Setup implements a zero-trust security model using defense-in-depth with AppArmor, Firejail, rootless containers, and default-deny networking.

## Security Layers

| Layer | Scope | Tool |
|-------|-------|------|
| Mandatory Access Control | Browsers, AI agents, containers | AppArmor (enforcing) |
| Application Sandboxing | Browsers, host AI tools | Firejail |
| Container Isolation | All Python/Node tools | Rootless Podman |
| Network Filtering | System-wide | firewalld (default-deny) |

## AppArmor

Profiles are deployed in enforcing mode for:
- Zen Browser and Thorium
- Kiro CLI and Claude Code
- All AI agent containers

```bash
# Check profile status
aa-status

# View denials
journalctl -k | grep apparmor

# Temporarily disable a profile
aa-complain /etc/apparmor.d/usr.bin.zen-browser

# Re-enable enforcing
aa-enforce /etc/apparmor.d/usr.bin.zen-browser
```

Kernel boot parameters include: `apparmor=1 security=apparmor`

## Firejail

Browsers and host AI tools are sandboxed with:
- Filesystem restricted to `~/Downloads` and app-specific config
- Private `/tmp` (isolated from host)
- Blocked access to private IP ranges

```bash
# Run with Firejail
firejail zen-browser

# Check active sandboxes
firejail --list

# View profile
cat /etc/firejail/zen-browser.profile
```

## Firewalld (Default-Deny)

Only allowed outbound connections:
- DNS (port 53)
- HTTP (port 80)
- HTTPS (port 443)
- SSH (port 22)

All other traffic is blocked by default.

```bash
# Check firewall status
firewall-cmd --state

# List active rules
firewall-cmd --list-all

# Temporarily allow a port
firewall-cmd --add-port=8080/tcp --timeout=3600
```

## Container Network Isolation

All AI agent containers are restricted to localhost-only networking:
- Cannot reach external services directly
- Communicate with host via loopback only
- API keys accessed via encrypted pass store (read-only mount)

## Violation Logging

AppArmor violations logged to `/var/log/apparmor/violations.log` and displayed in the `hypr-dash` TUI security panel (last 100 entries, newest-first).

## Troubleshooting

- App blocked unexpectedly: check `dmesg | grep DENIED` for AppArmor denials
- Can't access internet: verify firewalld allows DNS+HTTPS with `firewall-cmd --list-all`
- Container networking fails: check Podman slirp4netns mode
- New tool blocked: create or update AppArmor profile in `config/security/apparmor/`
