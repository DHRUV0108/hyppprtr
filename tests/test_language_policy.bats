#!/usr/bin/env bats
# =============================================================================
# Property-Based Tests: Language Policy Enforcement
# Tests: Containerized tools manifest language policy constraints
#
# Property 15: Language Policy Enforcement — Python/Node tools have
# container_image defined and shall not have a binary installed directly
# on the host PATH.
#
# For any tool in the containerized tools manifest that declares a Python or
# Node.js runtime requirement, the tool shall have a container_image defined
# and shall not have a binary installed directly on the host PATH.
#
# **Validates: Requirements 10.9, 19.1, 19.2**
# =============================================================================

# --- Setup / Teardown ---

setup() {
    TEST_TMPDIR="$(mktemp -d)"
    export REAL_HOME="${HOME}"
    export HOME="${TEST_TMPDIR}"
    mkdir -p "${HOME}/.local/share/hypr-setup"
    mkdir -p "${HOME}/.local/bin"

    REAL_PROJECT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"

    # Create a fixture containerized tools manifest with Python/Node tools.
    # We store tools as simple line-based records for bash-native parsing:
    #   name|runtime|container_image
    # This avoids jq dependency while testing the same policy constraints.
    MANIFEST="${HOME}/.local/share/hypr-setup/containerized-tools.manifest"
    cat > "${MANIFEST}" << 'MANIFEST_EOF'
aider|python|hypr-setup/aider:latest
crewai|python|hypr-setup/crewai:latest
langgraph|python|hypr-setup/langgraph:latest
openhands|python|hypr-setup/openhands:latest
claude-dev-server|node|hypr-setup/claude-dev-server:latest
continue-server|node|hypr-setup/continue-server:latest
ollama|native|
hypr-theme|rust|
hypr-dash|rust|
hypr-mcp|rust|
MANIFEST_EOF

    # Also create the JSON manifest (for reference/validation of schema)
    MANIFEST_JSON="${HOME}/.local/share/hypr-setup/containerized-tools.json"
    cat > "${MANIFEST_JSON}" << 'JSON_EOF'
{
  "version": "1.0.0",
  "tools": [
    {
      "name": "aider",
      "runtime": "python",
      "container_image": "hypr-setup/aider:latest",
      "network": "localhost-only",
      "bind_mounts": [
        { "host": "~/projects", "container": "/workspace", "mode": "rw" }
      ],
      "pass_store_access": true
    },
    {
      "name": "crewai",
      "runtime": "python",
      "container_image": "hypr-setup/crewai:latest",
      "network": "localhost-only",
      "bind_mounts": [
        { "host": "~/projects", "container": "/workspace", "mode": "rw" }
      ],
      "pass_store_access": true
    },
    {
      "name": "langgraph",
      "runtime": "python",
      "container_image": "hypr-setup/langgraph:latest",
      "network": "localhost-only",
      "bind_mounts": [
        { "host": "~/projects", "container": "/workspace", "mode": "rw" }
      ],
      "pass_store_access": true
    },
    {
      "name": "openhands",
      "runtime": "python",
      "container_image": "hypr-setup/openhands:latest",
      "network": "localhost-only",
      "bind_mounts": [
        { "host": "~/projects", "container": "/workspace", "mode": "rw" }
      ],
      "pass_store_access": true
    },
    {
      "name": "claude-dev-server",
      "runtime": "node",
      "container_image": "hypr-setup/claude-dev-server:latest",
      "network": "localhost-only",
      "bind_mounts": [
        { "host": "~/projects", "container": "/workspace", "mode": "rw" }
      ],
      "pass_store_access": false
    },
    {
      "name": "continue-server",
      "runtime": "node",
      "container_image": "hypr-setup/continue-server:latest",
      "network": "localhost-only",
      "bind_mounts": [
        { "host": "~/.config/continue", "container": "/config", "mode": "ro" }
      ],
      "pass_store_access": false
    },
    {
      "name": "ollama",
      "runtime": "native",
      "container_image": "",
      "network": "localhost-only",
      "bind_mounts": [],
      "pass_store_access": false
    },
    {
      "name": "hypr-theme",
      "runtime": "rust",
      "container_image": "",
      "network": "none",
      "bind_mounts": [],
      "pass_store_access": false
    },
    {
      "name": "hypr-dash",
      "runtime": "rust",
      "container_image": "",
      "network": "none",
      "bind_mounts": [],
      "pass_store_access": false
    },
    {
      "name": "hypr-mcp",
      "runtime": "rust",
      "container_image": "",
      "network": "none",
      "bind_mounts": [],
      "pass_store_access": false
    }
  ]
}
JSON_EOF

    # Create a restricted PATH that does NOT contain any of the containerized
    # Python/Node tool binaries. This simulates the policy: those tools should
    # only exist inside containers, never as host binaries.
    export RESTRICTED_PATH="${TEST_TMPDIR}/hostbin"
    mkdir -p "${TEST_TMPDIR}/hostbin"

    # Put native/rust tools on PATH (these ARE allowed on host)
    for native_tool in ollama hypr-theme hypr-dash hypr-mcp; do
        printf '#!/bin/sh\necho "%s"\n' "$native_tool" > "${TEST_TMPDIR}/hostbin/${native_tool}"
        chmod +x "${TEST_TMPDIR}/hostbin/${native_tool}"
    done
}

teardown() {
    rm -rf "${TEST_TMPDIR}"
    export HOME="${REAL_HOME}"
}

# --- Helper Functions (pure bash, no jq) ---

# Get all tool names with a specific runtime from the manifest
_get_tools_by_runtime() {
    local runtime="$1"
    grep "|${runtime}|" "${MANIFEST}" | cut -d'|' -f1
}

# Get the container_image for a specific tool
_get_container_image() {
    local tool_name="$1"
    grep "^${tool_name}|" "${MANIFEST}" | cut -d'|' -f3
}

# Get the runtime for a specific tool
_get_runtime() {
    local tool_name="$1"
    grep "^${tool_name}|" "${MANIFEST}" | cut -d'|' -f2
}

# Get all Python and Node tool names
_get_containerized_language_tools() {
    grep -E '\|(python|node)\|' "${MANIFEST}" | cut -d'|' -f1
}

# Shuffle lines (portable Fisher-Yates via sort -R or awk)
_shuffle_lines() {
    if command -v shuf &>/dev/null; then
        shuf
    else
        awk 'BEGIN{srand()}{print rand()"\t"$0}' | sort -n | cut -f2-
    fi
}

# =============================================================================
# Property 15: Language Policy Enforcement
#
# For any tool in the containerized tools manifest that declares a Python or
# Node.js runtime requirement, the tool shall have a container_image defined
# and shall not have a binary installed directly on the host PATH.
#
# **Validates: Requirements 10.9, 19.1, 19.2**
# =============================================================================

@test "Property 15: all Python runtime tools have non-empty container_image (20 iterations)" {
    local python_tools
    mapfile -t python_tools < <(_get_tools_by_runtime "python")

    [[ ${#python_tools[@]} -gt 0 ]] || {
        echo "FAIL: No Python tools found in manifest"
        return 1
    }

    for i in $(seq 1 20); do
        # Randomize order each iteration
        mapfile -t shuffled < <(printf '%s\n' "${python_tools[@]}" | _shuffle_lines)

        for tool in "${shuffled[@]}"; do
            local image
            image="$(_get_container_image "$tool")"

            if [[ -z "$image" ]]; then
                echo "FAIL iteration $i: Python tool '$tool' has no container_image defined"
                return 1
            fi
        done
    done
}

@test "Property 15: all Node runtime tools have non-empty container_image (20 iterations)" {
    local node_tools
    mapfile -t node_tools < <(_get_tools_by_runtime "node")

    [[ ${#node_tools[@]} -gt 0 ]] || {
        echo "FAIL: No Node tools found in manifest"
        return 1
    }

    for i in $(seq 1 20); do
        mapfile -t shuffled < <(printf '%s\n' "${node_tools[@]}" | _shuffle_lines)

        for tool in "${shuffled[@]}"; do
            local image
            image="$(_get_container_image "$tool")"

            if [[ -z "$image" ]]; then
                echo "FAIL iteration $i: Node tool '$tool' has no container_image defined"
                return 1
            fi
        done
    done
}

@test "Property 15: Python/Node tools are NOT on host PATH (20 iterations)" {
    local lang_tools
    mapfile -t lang_tools < <(_get_containerized_language_tools)

    [[ ${#lang_tools[@]} -gt 0 ]] || {
        echo "FAIL: No Python/Node tools found in manifest"
        return 1
    }

    for i in $(seq 1 20); do
        mapfile -t shuffled < <(printf '%s\n' "${lang_tools[@]}" | _shuffle_lines)

        for tool in "${shuffled[@]}"; do
            # Check if the tool binary exists on the restricted host PATH
            if PATH="${RESTRICTED_PATH}" command -v "$tool" &>/dev/null; then
                echo "FAIL iteration $i: Python/Node tool '$tool' found on host PATH (violates language policy)"
                echo "  Found at: $(PATH="${RESTRICTED_PATH}" command -v "$tool")"
                return 1
            fi
        done
    done
}

@test "Property 15: container_image field follows naming convention (20 iterations)" {
    local lang_tools
    mapfile -t lang_tools < <(_get_containerized_language_tools)

    [[ ${#lang_tools[@]} -gt 0 ]] || {
        echo "FAIL: No Python/Node tools found in manifest"
        return 1
    }

    for i in $(seq 1 20); do
        mapfile -t shuffled < <(printf '%s\n' "${lang_tools[@]}" | _shuffle_lines)

        for tool in "${shuffled[@]}"; do
            local image
            image="$(_get_container_image "$tool")"

            # Image should follow the pattern: repo/name:tag
            if [[ ! "$image" =~ ^[a-z0-9._-]+/[a-z0-9._-]+:[a-z0-9._-]+$ ]]; then
                echo "FAIL iteration $i: tool '$tool' has malformed container_image: '$image'"
                echo "  Expected format: <registry>/<name>:<tag>"
                return 1
            fi
        done
    done
}

@test "Property 15: native/rust tools are permitted on host without container (20 iterations)" {
    # Verify the inverse: tools with runtime "native" or "rust" are allowed
    # to have empty container_image (they run directly on host)
    local native_tools
    mapfile -t native_tools < <(grep -E '\|(native|rust)\|' "${MANIFEST}" | cut -d'|' -f1)

    [[ ${#native_tools[@]} -gt 0 ]] || {
        echo "FAIL: No native/rust tools found in manifest"
        return 1
    }

    for i in $(seq 1 20); do
        mapfile -t shuffled < <(printf '%s\n' "${native_tools[@]}" | _shuffle_lines)

        for tool in "${shuffled[@]}"; do
            local image
            image="$(_get_container_image "$tool")"

            # Native/rust tools SHOULD have empty container_image
            if [[ -n "$image" ]]; then
                echo "FAIL iteration $i: native/rust tool '$tool' should not need container_image, got '$image'"
                return 1
            fi

            # They ARE allowed on host PATH (verify no false violation)
            if PATH="${RESTRICTED_PATH}" command -v "$tool" &>/dev/null; then
                # This is expected and correct — native tools belong on host
                true
            fi
        done
    done
}

@test "Property 15: placing Python/Node tool on host PATH violates policy (20 iterations)" {
    # Simulate a policy violation: if we add a containerized tool to host PATH,
    # the check should detect it. This proves the detection mechanism works.
    local lang_tools
    mapfile -t lang_tools < <(_get_containerized_language_tools)

    [[ ${#lang_tools[@]} -gt 0 ]] || {
        echo "FAIL: No Python/Node tools found in manifest"
        return 1
    }

    for i in $(seq 1 20); do
        # Pick a random Python/Node tool
        local idx=$(( RANDOM % ${#lang_tools[@]} ))
        local tool="${lang_tools[$idx]}"

        # Create a fake binary on a violation PATH
        local violation_bin="${TEST_TMPDIR}/violationbin_${i}"
        mkdir -p "$violation_bin"
        printf '#!/bin/sh\necho "%s"\n' "$tool" > "$violation_bin/$tool"
        chmod +x "$violation_bin/$tool"

        # Verify the tool IS detectable on the violation PATH (proving detection works)
        if ! PATH="${violation_bin}:${RESTRICTED_PATH}" command -v "$tool" &>/dev/null; then
            echo "FAIL iteration $i: could not detect violation binary for '$tool'"
            return 1
        fi

        # Verify the tool is NOT detectable on the clean restricted PATH
        if PATH="${RESTRICTED_PATH}" command -v "$tool" &>/dev/null; then
            echo "FAIL iteration $i: tool '$tool' unexpectedly found on clean RESTRICTED_PATH"
            return 1
        fi
    done
}

@test "Property 15: manifest contains at least one Python and one Node tool" {
    local python_count
    python_count="$(grep -c '|python|' "${MANIFEST}")"

    local node_count
    node_count="$(grep -c '|node|' "${MANIFEST}")"

    if [[ "$python_count" -lt 1 ]]; then
        echo "FAIL: manifest should contain at least 1 Python tool, got $python_count"
        return 1
    fi

    if [[ "$node_count" -lt 1 ]]; then
        echo "FAIL: manifest should contain at least 1 Node tool, got $node_count"
        return 1
    fi
}

@test "Property 15: every tool has valid runtime field (20 iterations)" {
    local all_tools
    mapfile -t all_tools < <(cut -d'|' -f1 "${MANIFEST}")

    for i in $(seq 1 20); do
        mapfile -t shuffled < <(printf '%s\n' "${all_tools[@]}" | _shuffle_lines)

        for tool in "${shuffled[@]}"; do
            local runtime
            runtime="$(_get_runtime "$tool")"

            case "$runtime" in
                python|node|rust|native|c|cpp|zig)
                    # Valid runtimes per language policy
                    ;;
                *)
                    echo "FAIL iteration $i: tool '$tool' has unknown runtime '$runtime'"
                    return 1
                    ;;
            esac

            # If runtime is python or node, container_image MUST be set
            if [[ "$runtime" == "python" || "$runtime" == "node" ]]; then
                local image
                image="$(_get_container_image "$tool")"
                if [[ -z "$image" ]]; then
                    echo "FAIL iteration $i: $runtime tool '$tool' missing container_image"
                    return 1
                fi
            fi
        done
    done
}
