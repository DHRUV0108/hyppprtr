use serde::Serialize;
use std::fs;
use std::path::Path;
use std::process::Command;

/// Maximum number of AppArmor log entries to display.
const MAX_ENTRIES: usize = 100;

/// Unreachable indicator shown when log source is unavailable.
const UNREACHABLE_INDICATOR: &str = "⊘ unreachable";

/// A parsed AppArmor security event entry.
#[derive(Debug, Clone, Serialize)]
pub struct AppArmorEvent {
    pub timestamp: String,
    pub action: String,
    pub profile: String,
    pub operation: String,
    pub name: String,
    pub raw_line: String,
}

/// Result of reading AppArmor logs.
#[derive(Debug, Clone, Serialize)]
pub struct SecurityLog {
    pub entries: Vec<AppArmorEvent>,
    pub source: String,
    pub available: bool,
}

/// Read AppArmor logs, trying /var/log/audit/audit.log first, then journalctl.
/// Returns at most 100 entries, sorted newest-first (Property 16).
pub fn read_apparmor_logs() -> SecurityLog {
    // Try /var/log/audit/audit.log first
    let audit_path = Path::new("/var/log/audit/audit.log");
    if audit_path.exists() {
        if let Ok(content) = fs::read_to_string(audit_path) {
            let entries = parse_audit_log(&content);
            if !entries.is_empty() {
                return SecurityLog {
                    entries,
                    source: "audit.log".to_string(),
                    available: true,
                };
            }
        }
    }

    // Fallback: try journalctl for AppArmor messages
    if let Ok(output) = Command::new("journalctl")
        .args(["--no-pager", "-n", "500", "-g", "apparmor", "--output=short-iso"])
        .output()
    {
        if output.status.success() {
            let content = String::from_utf8_lossy(&output.stdout);
            let entries = parse_journalctl_output(&content);
            if !entries.is_empty() {
                return SecurityLog {
                    entries,
                    source: "journalctl".to_string(),
                    available: true,
                };
            }
        }
    }

    // Neither source available
    SecurityLog {
        entries: Vec::new(),
        source: UNREACHABLE_INDICATOR.to_string(),
        available: false,
    }
}

/// Parse AppArmor entries from /var/log/audit/audit.log format.
/// Format: type=AAS msg=audit(timestamp): apparmor="ACTION" operation="OP" profile="PROF" name="NAME" ...
fn parse_audit_log(content: &str) -> Vec<AppArmorEvent> {
    let mut entries: Vec<AppArmorEvent> = content
        .lines()
        .filter(|line| line.contains("apparmor"))
        .filter_map(|line| parse_audit_line(line))
        .collect();

    // Sort newest-first (reverse chronological)
    entries.reverse();

    // Cap at MAX_ENTRIES
    entries.truncate(MAX_ENTRIES);
    entries
}

/// Parse a single audit log line into an AppArmorEvent.
fn parse_audit_line(line: &str) -> Option<AppArmorEvent> {
    let timestamp = extract_field(line, "msg=audit(", ")")
        .unwrap_or_default();
    let action = extract_quoted_field(line, "apparmor=")
        .unwrap_or_else(|| "unknown".to_string());
    let operation = extract_quoted_field(line, "operation=")
        .unwrap_or_else(|| "unknown".to_string());
    let profile = extract_quoted_field(line, "profile=")
        .unwrap_or_else(|| "unknown".to_string());
    let name = extract_quoted_field(line, "name=")
        .unwrap_or_else(|| "".to_string());

    Some(AppArmorEvent {
        timestamp,
        action,
        profile,
        operation,
        name,
        raw_line: line.to_string(),
    })
}

/// Parse AppArmor entries from journalctl output.
fn parse_journalctl_output(content: &str) -> Vec<AppArmorEvent> {
    let mut entries: Vec<AppArmorEvent> = content
        .lines()
        .filter(|line| line.to_lowercase().contains("apparmor"))
        .map(|line| {
            let timestamp = line.split_whitespace().next().unwrap_or("").to_string();
            let action = extract_quoted_field(line, "apparmor=")
                .unwrap_or_else(|| "unknown".to_string());
            let operation = extract_quoted_field(line, "operation=")
                .unwrap_or_else(|| "unknown".to_string());
            let profile = extract_quoted_field(line, "profile=")
                .unwrap_or_else(|| "unknown".to_string());
            let name = extract_quoted_field(line, "name=")
                .unwrap_or_else(|| "".to_string());

            AppArmorEvent {
                timestamp,
                action,
                profile,
                operation,
                name,
                raw_line: line.to_string(),
            }
        })
        .collect();

    // Sort newest-first (entries from journalctl are already chronological, so reverse)
    entries.reverse();

    // Cap at MAX_ENTRIES
    entries.truncate(MAX_ENTRIES);
    entries
}

/// Extract a quoted field value from a log line.
/// e.g., extract_quoted_field(line, "profile=") extracts value between quotes after "profile="
fn extract_quoted_field(line: &str, key: &str) -> Option<String> {
    let start = line.find(key)?;
    let after_key = &line[start + key.len()..];
    if after_key.starts_with('"') {
        let content = &after_key[1..];
        let end = content.find('"').unwrap_or(content.len());
        Some(content[..end].to_string())
    } else {
        // Unquoted value — take until whitespace
        let end = after_key.find(' ').unwrap_or(after_key.len());
        Some(after_key[..end].to_string())
    }
}

/// Extract a field enclosed between start_delim and end_delim.
fn extract_field(line: &str, start_delim: &str, end_delim: &str) -> Option<String> {
    let start = line.find(start_delim)?;
    let after = &line[start + start_delim.len()..];
    let end = after.find(end_delim)?;
    Some(after[..end].to_string())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_audit_line() {
        let line = r#"type=AVC msg=audit(1705312200.123:456): apparmor="DENIED" operation="open" profile="usr.bin.zen-browser" name="/etc/shadow" pid=1234"#;
        let event = parse_audit_line(line).unwrap();
        assert_eq!(event.action, "DENIED");
        assert_eq!(event.operation, "open");
        assert_eq!(event.profile, "usr.bin.zen-browser");
        assert_eq!(event.name, "/etc/shadow");
        assert_eq!(event.timestamp, "1705312200.123:456");
    }

    #[test]
    fn test_parse_audit_log_caps_at_100() {
        let line = r#"type=AVC msg=audit(1705312200.123:456): apparmor="DENIED" operation="open" profile="test" name="/tmp/test""#;
        let content = (0..150).map(|_| line).collect::<Vec<_>>().join("\n");
        let entries = parse_audit_log(&content);
        assert!(entries.len() <= MAX_ENTRIES);
    }

    #[test]
    fn test_parse_audit_log_newest_first() {
        let content = r#"type=AVC msg=audit(1000.0:1): apparmor="DENIED" operation="open" profile="first" name="/a"
type=AVC msg=audit(2000.0:2): apparmor="DENIED" operation="open" profile="second" name="/b"
type=AVC msg=audit(3000.0:3): apparmor="DENIED" operation="open" profile="third" name="/c""#;
        let entries = parse_audit_log(content);
        // File is read top-to-bottom (oldest first), then reversed → newest first
        assert_eq!(entries[0].profile, "third");
        assert_eq!(entries[1].profile, "second");
        assert_eq!(entries[2].profile, "first");
    }

    #[test]
    fn test_extract_quoted_field() {
        let line = r#"apparmor="DENIED" operation="open" profile="test-profile""#;
        assert_eq!(
            extract_quoted_field(line, "apparmor="),
            Some("DENIED".to_string())
        );
        assert_eq!(
            extract_quoted_field(line, "profile="),
            Some("test-profile".to_string())
        );
        assert_eq!(extract_quoted_field(line, "nonexistent="), None);
    }
}

/// Property-based tests for AppArmor event display ordering.
/// **Validates: Requirements 11.2**
#[cfg(test)]
mod proptests {
    use super::*;
    use proptest::prelude::*;

    /// Strategy to generate a valid AppArmor action string.
    fn action_strategy() -> impl Strategy<Value = String> {
        prop_oneof![
            Just("DENIED".to_string()),
            Just("ALLOWED".to_string()),
            Just("STATUS".to_string()),
            Just("AUDIT".to_string()),
        ]
    }

    /// Strategy to generate a valid operation string.
    fn operation_strategy() -> impl Strategy<Value = String> {
        prop_oneof![
            Just("open".to_string()),
            Just("read".to_string()),
            Just("write".to_string()),
            Just("exec".to_string()),
            Just("mknod".to_string()),
            Just("link".to_string()),
        ]
    }

    /// Strategy to generate a profile name.
    fn profile_strategy() -> impl Strategy<Value = String> {
        prop_oneof![
            Just("usr.bin.zen-browser".to_string()),
            Just("usr.bin.thorium".to_string()),
            Just("usr.bin.claude".to_string()),
            Just("usr.bin.kiro".to_string()),
            Just("podman-ai-agent".to_string()),
        ]
    }

    /// Strategy to generate a target file path name.
    fn name_strategy() -> impl Strategy<Value = String> {
        prop_oneof![
            Just("/etc/shadow".to_string()),
            Just("/tmp/test".to_string()),
            Just("/home/user/.ssh/id_ed25519".to_string()),
            Just("/proc/self/maps".to_string()),
            Just("/usr/lib/libssl.so".to_string()),
        ]
    }

    /// Build a single audit log line with a given timestamp and sequence number.
    fn build_audit_line(
        timestamp: f64,
        seq: u32,
        action: &str,
        operation: &str,
        profile: &str,
        name: &str,
    ) -> String {
        format!(
            r#"type=AVC msg=audit({:.3}:{}): apparmor="{}" operation="{}" profile="{}" name="{}""#,
            timestamp, seq, action, operation, profile, name
        )
    }

    /// Strategy to generate a full audit log content with 0..500 entries.
    /// Each entry has an increasing timestamp (simulating chronological file order).
    fn audit_log_strategy() -> impl Strategy<Value = (Vec<f64>, String)> {
        (0usize..=500).prop_flat_map(|count| {
            let entries = proptest::collection::vec(
                (
                    // Timestamp: Unix epoch range (unique per entry)
                    1_000_000_000.0f64..2_000_000_000.0f64,
                    // Sequence number
                    1u32..10000u32,
                    action_strategy(),
                    operation_strategy(),
                    profile_strategy(),
                    name_strategy(),
                ),
                count,
            );

            entries.prop_map(|items| {
                // Sort items by timestamp to simulate chronological file order
                let mut sorted_items = items.clone();
                sorted_items.sort_by(|a, b| a.0.partial_cmp(&b.0).unwrap());

                let timestamps: Vec<f64> = sorted_items.iter().map(|i| i.0).collect();

                let lines: Vec<String> = sorted_items
                    .iter()
                    .map(|(ts, seq, action, op, prof, name)| {
                        build_audit_line(*ts, *seq, action, op, prof, name)
                    })
                    .collect();

                (timestamps, lines.join("\n"))
            })
        })
    }

    proptest! {
        #![proptest_config(ProptestConfig::with_cases(20))]

        /// Property 16: AppArmor Event Display Ordering
        /// For any set of AppArmor log entries (0 to 500), parse_audit_log shall:
        /// 1. Return at most 100 entries
        /// 2. Return entries sorted newest-first (descending timestamp order)
        ///
        /// **Validates: Requirements 11.2**
        #[test]
        fn prop_apparmor_event_display_ordering(
            (timestamps, content) in audit_log_strategy()
        ) {
            let entries = parse_audit_log(&content);

            // Property: at most MAX_ENTRIES (100)
            prop_assert!(
                entries.len() <= MAX_ENTRIES,
                "Expected at most {} entries, got {}",
                MAX_ENTRIES,
                entries.len()
            );

            // Property: number of entries is min(input_count, 100)
            let expected_count = timestamps.len().min(MAX_ENTRIES);
            prop_assert_eq!(
                entries.len(),
                expected_count,
                "Expected exactly {} entries (min of {} input, {} max), got {}",
                expected_count,
                timestamps.len(),
                MAX_ENTRIES,
                entries.len()
            );

            // Property: sorted newest-first (timestamps descending)
            if entries.len() >= 2 {
                for i in 0..entries.len() - 1 {
                    let ts_current = parse_timestamp_value(&entries[i].timestamp);
                    let ts_next = parse_timestamp_value(&entries[i + 1].timestamp);

                    prop_assert!(
                        ts_current >= ts_next,
                        "Entries not sorted newest-first at index {}: {} < {}",
                        i,
                        ts_current,
                        ts_next
                    );
                }
            }

            // Property: if more than 100 entries, only the 100 most recent are shown
            if timestamps.len() > MAX_ENTRIES {
                // The entries should be from the 100 largest timestamps
                let mut sorted_ts = timestamps.clone();
                sorted_ts.sort_by(|a, b| b.partial_cmp(a).unwrap());
                let top_100: Vec<f64> = sorted_ts.into_iter().take(MAX_ENTRIES).collect();

                // The first entry should have the largest timestamp
                let first_ts = parse_timestamp_value(&entries[0].timestamp);
                let expected_first = top_100[0];
                // Allow small floating-point formatting tolerance
                prop_assert!(
                    (first_ts - expected_first).abs() < 0.01,
                    "First entry timestamp {} doesn't match expected newest {}",
                    first_ts,
                    expected_first
                );
            }
        }
    }

    /// Helper to parse the numeric timestamp from the extracted timestamp string.
    /// The timestamp format is "SECONDS.MILLIS:SEQ" — we extract just the seconds portion.
    fn parse_timestamp_value(ts: &str) -> f64 {
        // Timestamp format: "1705312200.123:456"
        // We need the part before the colon
        let before_colon = ts.split(':').next().unwrap_or("0");
        before_colon.parse::<f64>().unwrap_or(0.0)
    }
}
