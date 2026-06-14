mod ai_agents;
mod metrics;
mod security;
mod ui;

use std::io;
use std::time::{Duration, Instant};

use clap::Parser;
use crossterm::{
    event::{self, Event, KeyCode, KeyEventKind},
    execute,
    terminal::{disable_raw_mode, enable_raw_mode, EnterAlternateScreen, LeaveAlternateScreen},
};
use ratatui::prelude::*;
use sysinfo::System;
use crate::ai_agents::AiAgentsStatus;
use crate::metrics::SystemMetrics;
use crate::security::SecurityLog;
use crate::ui::AppState;

/// hypr-dash — Ratatui TUI system monitor for Hypr-Setup.
///
/// Displays real-time system metrics, AppArmor security events,
/// and AI agent container status.
#[derive(Parser, Debug)]
#[command(name = "hypr-dash", version, about)]
struct Cli {
    /// Output JSON snapshot to stdout instead of launching TUI.
    #[arg(long)]
    headless: bool,
}

/// JSON snapshot structure for --headless mode.
#[derive(serde::Serialize)]
struct HeadlessSnapshot {
    metrics: SystemMetrics,
    security: SecurityLog,
    ai_agents: AiAgentsStatus,
}

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let cli = Cli::parse();

    if cli.headless {
        run_headless().await
    } else {
        run_tui().await
    }
}

/// Run in headless mode: collect data and output as JSON snapshot.
async fn run_headless() -> Result<(), Box<dyn std::error::Error>> {
    let mut sys = System::new_all();
    sys.refresh_all();

    let snapshot = HeadlessSnapshot {
        metrics: metrics::collect_all(&sys),
        security: security::read_apparmor_logs(),
        ai_agents: ai_agents::collect_agent_status(),
    };

    let json = serde_json::to_string_pretty(&snapshot)?;
    println!("{}", json);
    Ok(())
}

/// Run the interactive TUI.
async fn run_tui() -> Result<(), Box<dyn std::error::Error>> {
    // Setup terminal
    enable_raw_mode()?;
    let mut stdout = io::stdout();
    execute!(stdout, EnterAlternateScreen)?;
    let backend = CrosstermBackend::new(stdout);
    let mut terminal = Terminal::new(backend)?;

    // Initialize system info
    let mut sys = System::new_all();
    sys.refresh_all();

    // Collect initial data — target initial render <500ms
    let start = Instant::now();
    let mut state = AppState {
        metrics: metrics::collect_all(&sys),
        security: security::read_apparmor_logs(),
        ai_agents: ai_agents::collect_agent_status(),
    };

    // Initial render
    terminal.draw(|frame| ui::render(frame, &state))?;
    let _initial_render_ms = start.elapsed().as_millis();
    // Log render time in debug builds
    #[cfg(debug_assertions)]
    eprintln!("Initial render: {}ms", _initial_render_ms);

    // Main event loop
    let mut last_agents_refresh = Instant::now();

    loop {
        // Poll for events with a short timeout to allow refresh ticks
        if event::poll(Duration::from_millis(100))? {
            if let Event::Key(key) = event::read()? {
                if key.kind == KeyEventKind::Press {
                    match key.code {
                        KeyCode::Char('q') | KeyCode::Esc => break,
                        KeyCode::Char('c')
                            if key
                                .modifiers
                                .contains(crossterm::event::KeyModifiers::CONTROL) =>
                        {
                            break
                        }
                        _ => {}
                    }
                }
            }
        }

        // Refresh system metrics every ~1s
        sys.refresh_all();
        state.metrics = metrics::collect_all(&sys);

        // Refresh security logs (relatively cheap)
        state.security = security::read_apparmor_logs();

        // Refresh AI agents every ~2s
        if last_agents_refresh.elapsed() >= Duration::from_secs(2) {
            state.ai_agents = ai_agents::collect_agent_status();
            last_agents_refresh = Instant::now();
        }

        // Redraw
        terminal.draw(|frame| ui::render(frame, &state))?;
    }

    // Restore terminal
    disable_raw_mode()?;
    execute!(terminal.backend_mut(), LeaveAlternateScreen)?;
    terminal.show_cursor()?;

    Ok(())
}
