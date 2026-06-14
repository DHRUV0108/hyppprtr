use serde::Serialize;
use std::fs;
use std::path::Path;
use sysinfo::System;

/// System metrics snapshot collected every 1 second.
#[derive(Debug, Clone, Serialize)]
pub struct SystemMetrics {
    pub cpu_thermals: Vec<ThermalZone>,
    pub memory: MemoryInfo,
    pub disk_io: Vec<DiskIoStats>,
    pub network: Vec<NetworkStats>,
}

#[derive(Debug, Clone, Serialize)]
pub struct ThermalZone {
    pub name: String,
    pub temp_celsius: f64,
}

#[derive(Debug, Clone, Serialize)]
pub struct MemoryInfo {
    pub total_mb: u64,
    pub used_mb: u64,
    pub available_mb: u64,
    pub swap_total_mb: u64,
    pub swap_used_mb: u64,
}

#[derive(Debug, Clone, Serialize)]
pub struct DiskIoStats {
    pub device: String,
    pub reads_completed: u64,
    pub writes_completed: u64,
    pub sectors_read: u64,
    pub sectors_written: u64,
}

#[derive(Debug, Clone, Serialize)]
pub struct NetworkStats {
    pub interface: String,
    pub rx_bytes: u64,
    pub tx_bytes: u64,
    pub rx_packets: u64,
    pub tx_packets: u64,
}

/// Indicates a data source is unreachable.
const UNREACHABLE_INDICATOR: &str = "⊘ unreachable";

/// Collect CPU thermal readings from /sys/class/thermal/thermal_zone*/temp.
/// Returns an "unreachable" entry if the path does not exist.
pub fn collect_thermals() -> Vec<ThermalZone> {
    let thermal_base = Path::new("/sys/class/thermal");
    if !thermal_base.exists() {
        return vec![ThermalZone {
            name: UNREACHABLE_INDICATOR.to_string(),
            temp_celsius: 0.0,
        }];
    }

    let mut zones = Vec::new();
    if let Ok(entries) = fs::read_dir(thermal_base) {
        for entry in entries.flatten() {
            let path = entry.path();
            let name = entry.file_name().to_string_lossy().to_string();
            if !name.starts_with("thermal_zone") {
                continue;
            }

            let temp_path = path.join("temp");
            let type_path = path.join("type");

            let zone_name = fs::read_to_string(&type_path)
                .map(|s| s.trim().to_string())
                .unwrap_or(name);

            if let Ok(temp_str) = fs::read_to_string(&temp_path) {
                if let Ok(millidegrees) = temp_str.trim().parse::<i64>() {
                    zones.push(ThermalZone {
                        name: zone_name,
                        temp_celsius: millidegrees as f64 / 1000.0,
                    });
                }
            }
        }
    }

    if zones.is_empty() {
        zones.push(ThermalZone {
            name: UNREACHABLE_INDICATOR.to_string(),
            temp_celsius: 0.0,
        });
    }

    zones
}

/// Collect memory usage via sysinfo.
pub fn collect_memory(sys: &System) -> MemoryInfo {
    let total = sys.total_memory() / (1024 * 1024);
    let used = sys.used_memory() / (1024 * 1024);
    let available = sys.available_memory() / (1024 * 1024);
    let swap_total = sys.total_swap() / (1024 * 1024);
    let swap_used = sys.used_swap() / (1024 * 1024);

    MemoryInfo {
        total_mb: total,
        used_mb: used,
        available_mb: available,
        swap_total_mb: swap_total,
        swap_used_mb: swap_used,
    }
}

/// Collect disk I/O stats from /proc/diskstats.
/// Returns an "unreachable" entry if /proc/diskstats does not exist.
pub fn collect_disk_io() -> Vec<DiskIoStats> {
    let diskstats_path = Path::new("/proc/diskstats");
    if !diskstats_path.exists() {
        return vec![DiskIoStats {
            device: UNREACHABLE_INDICATOR.to_string(),
            reads_completed: 0,
            writes_completed: 0,
            sectors_read: 0,
            sectors_written: 0,
        }];
    }

    let mut stats = Vec::new();
    if let Ok(content) = fs::read_to_string(diskstats_path) {
        for line in content.lines() {
            let fields: Vec<&str> = line.split_whitespace().collect();
            if fields.len() < 14 {
                continue;
            }

            let device = fields[2].to_string();
            // Skip partition entries (e.g., sda1) — only show whole devices
            if device.chars().last().map_or(false, |c| c.is_ascii_digit())
                && device.len() > 3
                && device[..device.len() - 1]
                    .chars()
                    .last()
                    .map_or(false, |c| c.is_ascii_digit())
            {
                // This is likely a partition; include it anyway for visibility
            }

            let reads_completed = fields[3].parse().unwrap_or(0);
            let sectors_read = fields[5].parse().unwrap_or(0);
            let writes_completed = fields[7].parse().unwrap_or(0);
            let sectors_written = fields[9].parse().unwrap_or(0);

            // Filter out devices with zero activity
            if reads_completed == 0 && writes_completed == 0 {
                continue;
            }

            stats.push(DiskIoStats {
                device,
                reads_completed,
                writes_completed,
                sectors_read,
                sectors_written,
            });
        }
    }

    if stats.is_empty() {
        stats.push(DiskIoStats {
            device: UNREACHABLE_INDICATOR.to_string(),
            reads_completed: 0,
            writes_completed: 0,
            sectors_read: 0,
            sectors_written: 0,
        });
    }

    stats
}

/// Collect network stats from /proc/net/dev.
/// Returns an "unreachable" entry if /proc/net/dev does not exist.
pub fn collect_network() -> Vec<NetworkStats> {
    let netdev_path = Path::new("/proc/net/dev");
    if !netdev_path.exists() {
        return vec![NetworkStats {
            interface: UNREACHABLE_INDICATOR.to_string(),
            rx_bytes: 0,
            tx_bytes: 0,
            rx_packets: 0,
            tx_packets: 0,
        }];
    }

    let mut stats = Vec::new();
    if let Ok(content) = fs::read_to_string(netdev_path) {
        for line in content.lines().skip(2) {
            // Skip header lines
            let parts: Vec<&str> = line.splitn(2, ':').collect();
            if parts.len() != 2 {
                continue;
            }

            let interface = parts[0].trim().to_string();
            let fields: Vec<&str> = parts[1].split_whitespace().collect();
            if fields.len() < 10 {
                continue;
            }

            let rx_bytes: u64 = fields[0].parse().unwrap_or(0);
            let rx_packets: u64 = fields[1].parse().unwrap_or(0);
            let tx_bytes: u64 = fields[8].parse().unwrap_or(0);
            let tx_packets: u64 = fields[9].parse().unwrap_or(0);

            // Skip loopback
            if interface == "lo" {
                continue;
            }

            stats.push(NetworkStats {
                interface,
                rx_bytes,
                tx_bytes,
                rx_packets,
                tx_packets,
            });
        }
    }

    if stats.is_empty() {
        stats.push(NetworkStats {
            interface: UNREACHABLE_INDICATOR.to_string(),
            rx_bytes: 0,
            tx_bytes: 0,
            rx_packets: 0,
            tx_packets: 0,
        });
    }

    stats
}

/// Collect a full system metrics snapshot.
pub fn collect_all(sys: &System) -> SystemMetrics {
    SystemMetrics {
        cpu_thermals: collect_thermals(),
        memory: collect_memory(sys),
        disk_io: collect_disk_io(),
        network: collect_network(),
    }
}
