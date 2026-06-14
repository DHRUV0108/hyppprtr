# Verification Suite

Hypr-Setup includes a post-install verification system that validates all installed components are functional, producing a terminal report card and JSON report with remediation suggestions.

## How It Works

1. Reads `~/.local/share/hypr-setup/state.json` to determine which modules were installed
2. Runs component-specific checks for each completed module
3. Skips hardware-dependent checks if hardware is absent
4. Enforces 30-second timeout per individual check
5. Outputs terminal report card with ✓/✗/⊘ (pass/fail/skipped)
6. Writes detailed JSON report to `~/.local/share/hypr-setup/verification-report.json`

## Running Verification

```bash
# Run full verification suite
./scripts/verify.sh

# Check specific component (within the script logic)
# The suite automatically tests only installed modules
```

## Checks Performed

| Component | Verification Method |
|-----------|-------------------|
| Hyprland | Headless launch, exit code 0 within 10s |
| SDDM | `systemctl is-active sddm` |
| PipeWire | `systemctl --user is-active pipewire` |
| TLP | `systemctl is-active tlp` |
| Docker | `docker run --rm hello-world` (rootless) |
| Podman | DNS resolution + HTTP GET from container |
| Theme Engine | Apply + revert theme (3s each) |
| Touchscreen | Input device detected + SwayNC running |
| Firewalld | `firewall-cmd --state` |
| AppArmor | `aa-status` shows enforcing profiles |

## Report Format

Terminal output:
```
✓ Hyprland        — compositor launches successfully
✓ PipeWire        — audio pipeline active
✗ Docker          — permission denied on socket
⊘ Touchscreen     — hardware not detected (skipped)
```

JSON report includes remediation suggestions for failures:
```json
{
  "component": "docker-rootless",
  "status": "fail",
  "error": "permission denied on /run/user/1000/docker.sock",
  "remediation": "Run: systemctl --user enable --now docker.service"
}
```

## Troubleshooting

- Verification hangs: a check exceeded the 30s timeout (check network-dependent tests)
- All checks skipped: verify `state.json` exists and has completed modules
- Report not written: check write permissions on `~/.local/share/hypr-setup/`
- False failures: some checks require a running Wayland session (run from Hyprland)
