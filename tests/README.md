# Tests

## Prerequisites

- [bats-core](https://github.com/bats-core/bats-core) (Bash Automated Testing System)
- `jq` (JSON processor, used by state management)
- `bash` 4.0+ (for associative arrays)
- Standard Unix utilities: `sed`, `grep`, `sort`, `mktemp`, `shuf`

## Install bats-core (Arch Linux)

```bash
sudo pacman -S bash-bats jq
```

## Running Tests

```bash
# Run all tests
bats tests/

# Run orchestrator property tests only
bats tests/test_orchestrator.bats

# Verbose output
bats --verbose-run tests/test_orchestrator.bats
```

## Test Structure

- `test_orchestrator.bats` — Property tests for install.sh CLI and module orchestrator
  - Property 1: Module Execution Order (Req 1.1)
  - Property 2: Module Filtering Correctness (Req 1.2)
  - Property 5: Continue-On-Failure Resilience (Req 1.9)
  - Property 6: Invalid Module Name Rejection (Req 1.10)
  - Property 7: Summary Report Accuracy (Req 1.11)
  - Property 19: Idempotent Execution (Req 20.3, 20.5)

- `test_logger.bats` — Property tests for lib/common.sh logger functions
  - Property 3: Log Timestamp Format (Req 1.4)
  - Property 4: ANSI Color Severity Mapping (Req 1.5)

Each property includes both fixed examples and randomized iterations (100+).
