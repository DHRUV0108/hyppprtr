# System Optimization

Hypr-Setup applies hardware-specific optimizations for the HP EliteBook 840 G1 (4th-gen Intel, Intel HD 4400) focusing on power management, memory efficiency, and I/O performance.

## Optimization Stack

| Tool | Purpose | Service |
|------|---------|---------|
| TLP | Power management (charge thresholds) | `tlp.service` |
| auto-cpufreq | Dynamic CPU frequency scaling | `auto-cpufreq.service` |
| thermald | Intel thermal management | `thermald.service` |
| zram-generator | Compressed swap in RAM | `systemd-zram-setup@zram0` |
| ananicy-cpp | Process priority management | `ananicy-cpp.service` |
| preload | App preloading (usage patterns) | `preload.service` |
| irqbalance | Interrupt distribution | `irqbalance.service` |
| earlyoom | OOM killer (5% mem threshold) | `earlyoom.service` |

## Power Management (TLP)

- Battery charge start threshold: 75%
- Battery charge stop threshold: 80%
- CPU governor managed by TLP (auto-cpufreq defers)

```bash
# Check TLP status
tlp-stat -s

# Check battery info
tlp-stat -b

# Force battery mode
tlp bat

# Force AC mode
tlp ac
```

## Memory (zram)

- Compression algorithm: zstd
- Size: 50% of physical RAM
- Replaces traditional swap partition

```bash
# Check zram status
zramctl

# View memory pressure
cat /proc/meminfo | grep -i swap
```

## GPU / Video Acceleration

- Intel i915 GuC/HuC firmware loading enabled
- intel-media-driver installed for VA-API hardware video decoding
- Hardware decode works in mpv, browsers (if enabled)

```bash
# Verify VA-API
vainfo

# Test hardware decode in mpv
mpv --hwdec=auto video.mp4
```

## SSD Optimizations

- `fstrim.timer` enabled (weekly TRIM)
- `noatime` mount option (reduces write amplification)
- I/O scheduler: `mq-deadline` (optimal for NVMe/SSD)

```bash
# Manual TRIM
sudo fstrim -av

# Check I/O scheduler
cat /sys/block/sda/queue/scheduler
```

## Service Verification

```bash
# Check all optimization services
for svc in tlp auto-cpufreq thermald earlyoom irqbalance preload fstrim.timer; do
  systemctl is-active $svc
done
```

## Troubleshooting

- Battery draining fast: check `tlp-stat -s` for active profile
- System sluggish: verify earlyoom isn't killing processes (`journalctl -u earlyoom`)
- Overheating: check `thermald` status and `sensors` output
- zram full: check with `zramctl`, increase size in `/etc/systemd/zram-generator.conf`
- Video stuttering: verify VA-API with `vainfo`, check `intel-media-driver` installed
