#!/bin/bash
# Hypr-Setup — ANSI color definitions
# Provides color variables for terminal output formatting

# Severity-level colors
COLOR_INFO='\033[0;34m'      # Blue
COLOR_SUCCESS='\033[0;32m'   # Green
COLOR_WARN='\033[0;33m'      # Yellow
COLOR_ERROR='\033[0;31m'     # Red

# Reset
COLOR_RESET='\033[0m'

# Export for use in subshells
export COLOR_INFO COLOR_SUCCESS COLOR_WARN COLOR_ERROR COLOR_RESET
