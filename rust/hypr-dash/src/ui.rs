use ratatui::{
    layout::{Constraint, Direction, Layout, Rect},
    style::{Color, Modifier, Style},
    text::{Line, Span},
    widgets::{Block, Borders, Cell, Paragraph, Row, Table},
    Frame,
};

use crate::ai_agents::{AiAgentsStatus, ContainerStatus};
use crate::metrics::SystemMetrics;
use crate::security::SecurityLog;

/// Application state holding all panel data.
#[derive(Debug, Clone)]
pub struct AppState {
    pub metrics: SystemMetrics,
    pub security: SecurityLog,
    pub ai_agents: AiAgentsStatus,
}

/// Render the full TUI layout with three panels.
pub fn render(frame: &mut Frame, state: &AppState) {
    let chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([
            Constraint::Length(1),  // Title bar
            Constraint::Min(0),    // Main content
        ])
        .split(frame.area());

    // Title bar
    let title = Paragraph::new(Line::from(vec![
        Span::styled(
            " hypr-dash ",
            Style::default()
                .fg(Color::Black)
                .bg(Color::Cyan)
                .add_modifier(Modifier::BOLD),
        ),
        Span::raw(" System Monitor"),
    ]));
    frame.render_widget(title, chunks[0]);

    // Main content: split horizontally into left (metrics) and right (security + AI)
    let main_chunks = Layout::default()
        .direction(Direction::Horizontal)
        .constraints([Constraint::Percentage(50), Constraint::Percentage(50)])
        .split(chunks[1]);

    // Left panel: system metrics (top: thermals+memory, bottom: disk+network)
    let left_chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([Constraint::Percentage(50), Constraint::Percentage(50)])
        .split(main_chunks[0]);

    render_thermals_memory(frame, left_chunks[0], &state.metrics);
    render_disk_network(frame, left_chunks[1], &state.metrics);

    // Right panel: security (top) and AI agents (bottom)
    let right_chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([Constraint::Percentage(50), Constraint::Percentage(50)])
        .split(main_chunks[1]);

    render_security(frame, right_chunks[0], &state.security);
    render_ai_agents(frame, right_chunks[1], &state.ai_agents);
}

/// Render CPU thermals and memory usage panel.
fn render_thermals_memory(frame: &mut Frame, area: Rect, metrics: &SystemMetrics) {
    let block = Block::default()
        .title(" CPU Thermals & Memory ")
        .borders(Borders::ALL)
        .border_style(Style::default().fg(Color::Cyan));

    let inner = block.inner(area);
    frame.render_widget(block, area);

    let chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([Constraint::Percentage(50), Constraint::Percentage(50)])
        .split(inner);

    // Thermals
    let thermal_lines: Vec<Line> = metrics
        .cpu_thermals
        .iter()
        .map(|zone| {
            let color = if zone.temp_celsius > 80.0 {
                Color::Red
            } else if zone.temp_celsius > 60.0 {
                Color::Yellow
            } else {
                Color::Green
            };
            Line::from(vec![
                Span::raw(format!("  {} ", zone.name)),
                Span::styled(
                    format!("{:.1}°C", zone.temp_celsius),
                    Style::default().fg(color),
                ),
            ])
        })
        .collect();

    let thermals_widget = Paragraph::new(thermal_lines);
    frame.render_widget(thermals_widget, chunks[0]);

    // Memory
    let mem = &metrics.memory;
    let mem_pct = if mem.total_mb > 0 {
        (mem.used_mb as f64 / mem.total_mb as f64) * 100.0
    } else {
        0.0
    };
    let mem_color = if mem_pct > 90.0 {
        Color::Red
    } else if mem_pct > 70.0 {
        Color::Yellow
    } else {
        Color::Green
    };

    let memory_lines = vec![
        Line::from(vec![
            Span::raw("  RAM: "),
            Span::styled(
                format!("{} / {} MB ({:.0}%)", mem.used_mb, mem.total_mb, mem_pct),
                Style::default().fg(mem_color),
            ),
        ]),
        Line::from(vec![
            Span::raw("  Swap: "),
            Span::raw(format!("{} / {} MB", mem.swap_used_mb, mem.swap_total_mb)),
        ]),
        Line::from(vec![
            Span::raw("  Available: "),
            Span::styled(
                format!("{} MB", mem.available_mb),
                Style::default().fg(Color::Green),
            ),
        ]),
    ];

    let memory_widget = Paragraph::new(memory_lines);
    frame.render_widget(memory_widget, chunks[1]);
}

/// Render disk I/O and network throughput panel.
fn render_disk_network(frame: &mut Frame, area: Rect, metrics: &SystemMetrics) {
    let block = Block::default()
        .title(" Disk I/O & Network ")
        .borders(Borders::ALL)
        .border_style(Style::default().fg(Color::Blue));

    let inner = block.inner(area);
    frame.render_widget(block, area);

    let chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([Constraint::Percentage(50), Constraint::Percentage(50)])
        .split(inner);

    // Disk I/O table
    let disk_rows: Vec<Row> = metrics
        .disk_io
        .iter()
        .take(5)
        .map(|d| {
            Row::new(vec![
                Cell::from(d.device.clone()),
                Cell::from(format!("{}", d.reads_completed)),
                Cell::from(format!("{}", d.writes_completed)),
            ])
        })
        .collect();

    let disk_table = Table::new(
        disk_rows,
        [
            Constraint::Percentage(40),
            Constraint::Percentage(30),
            Constraint::Percentage(30),
        ],
    )
    .header(Row::new(vec!["Device", "Reads", "Writes"]).style(Style::default().fg(Color::White).add_modifier(Modifier::BOLD)));

    frame.render_widget(disk_table, chunks[0]);

    // Network
    let net_rows: Vec<Row> = metrics
        .network
        .iter()
        .take(5)
        .map(|n| {
            Row::new(vec![
                Cell::from(n.interface.clone()),
                Cell::from(format_bytes(n.rx_bytes)),
                Cell::from(format_bytes(n.tx_bytes)),
            ])
        })
        .collect();

    let net_table = Table::new(
        net_rows,
        [
            Constraint::Percentage(30),
            Constraint::Percentage(35),
            Constraint::Percentage(35),
        ],
    )
    .header(Row::new(vec!["Iface", "RX", "TX"]).style(Style::default().fg(Color::White).add_modifier(Modifier::BOLD)));

    frame.render_widget(net_table, chunks[1]);
}

/// Render AppArmor security events panel.
fn render_security(frame: &mut Frame, area: Rect, security: &SecurityLog) {
    let title = if security.available {
        format!(" AppArmor Events ({}) ", security.entries.len())
    } else {
        format!(" AppArmor Events [{}] ", security.source)
    };

    let block = Block::default()
        .title(title)
        .borders(Borders::ALL)
        .border_style(Style::default().fg(Color::Yellow));

    let inner = block.inner(area);
    frame.render_widget(block, area);

    if !security.available {
        let msg = Paragraph::new(Line::from(Span::styled(
            "  ⊘ unreachable — log source unavailable",
            Style::default().fg(Color::DarkGray),
        )));
        frame.render_widget(msg, inner);
        return;
    }

    let rows: Vec<Row> = security
        .entries
        .iter()
        .take(inner.height as usize)
        .map(|event| {
            let action_style = match event.action.as_str() {
                "DENIED" => Style::default().fg(Color::Red),
                "ALLOWED" => Style::default().fg(Color::Green),
                "AUDIT" => Style::default().fg(Color::Yellow),
                _ => Style::default().fg(Color::White),
            };
            Row::new(vec![
                Cell::from(Span::styled(event.action.clone(), action_style)),
                Cell::from(event.profile.clone()),
                Cell::from(event.operation.clone()),
            ])
        })
        .collect();

    let table = Table::new(
        rows,
        [
            Constraint::Percentage(20),
            Constraint::Percentage(40),
            Constraint::Percentage(40),
        ],
    )
    .header(Row::new(vec!["Action", "Profile", "Operation"]).style(Style::default().fg(Color::White).add_modifier(Modifier::BOLD)));

    frame.render_widget(table, inner);
}

/// Render AI agent container status and inference speed panel.
fn render_ai_agents(frame: &mut Frame, area: Rect, agents: &AiAgentsStatus) {
    let block = Block::default()
        .title(" AI Agents & Inference ")
        .borders(Borders::ALL)
        .border_style(Style::default().fg(Color::Magenta));

    let inner = block.inner(area);
    frame.render_widget(block, area);

    if !agents.runtime_available && agents.containers.is_empty() {
        let msg = Paragraph::new(Line::from(Span::styled(
            "  ⊘ unreachable — no container runtime found",
            Style::default().fg(Color::DarkGray),
        )));
        frame.render_widget(msg, inner);
        return;
    }

    let chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([Constraint::Percentage(60), Constraint::Percentage(40)])
        .split(inner);

    // Container status
    let container_rows: Vec<Row> = agents
        .containers
        .iter()
        .map(|agent| {
            let (status_str, color) = match agent.status {
                ContainerStatus::Running => ("●  running", Color::Green),
                ContainerStatus::Stopped => ("○  stopped", Color::Red),
                ContainerStatus::Unreachable => ("⊘  unreachable", Color::DarkGray),
            };
            Row::new(vec![
                Cell::from(agent.name.clone()),
                Cell::from(Span::styled(status_str, Style::default().fg(color))),
            ])
        })
        .collect();

    let container_table = Table::new(
        container_rows,
        [Constraint::Percentage(50), Constraint::Percentage(50)],
    )
    .header(Row::new(vec!["Agent", "Status"]).style(Style::default().fg(Color::White).add_modifier(Modifier::BOLD)));

    frame.render_widget(container_table, chunks[0]);

    // Inference speed
    let inference_lines: Vec<Line> = agents
        .inference
        .iter()
        .map(|inf| {
            if inf.available {
                let tps_str = inf
                    .tokens_per_second
                    .map(|t| format!("{:.1} tok/s", t))
                    .unwrap_or_else(|| "measuring...".to_string());
                Line::from(vec![
                    Span::raw(format!("  {} ", inf.model)),
                    Span::styled(tps_str, Style::default().fg(Color::Green)),
                ])
            } else {
                Line::from(Span::styled(
                    format!("  {} ⊘ unreachable", inf.model),
                    Style::default().fg(Color::DarkGray),
                ))
            }
        })
        .collect();

    let inference_widget = Paragraph::new(inference_lines);
    frame.render_widget(inference_widget, chunks[1]);
}

/// Format bytes into human-readable string.
fn format_bytes(bytes: u64) -> String {
    if bytes >= 1_073_741_824 {
        format!("{:.1} GB", bytes as f64 / 1_073_741_824.0)
    } else if bytes >= 1_048_576 {
        format!("{:.1} MB", bytes as f64 / 1_048_576.0)
    } else if bytes >= 1024 {
        format!("{:.1} KB", bytes as f64 / 1024.0)
    } else {
        format!("{} B", bytes)
    }
}
