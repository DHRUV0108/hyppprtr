#!/usr/bin/env bats
# =============================================================================
# Property-Based Tests: Shell Alias Correctness
# Tests: config/shell/aliases.zsh alias mappings
#
# Property 14: Shell Alias Correctness — each alias resolves to modern tool
# binary, not legacy
#
# **Validates: Requirements 7.5**
# =============================================================================

# --- Setup / Teardown ---

setup() {
    TEST_TMPDIR="$(mktemp -d)"
    REAL_PROJECT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"
    ALIASES_FILE="${REAL_PROJECT}/config/shell/aliases.zsh"

    # Define the expected alias mappings (legacy → modern)
    # Format: "legacy_cmd:modern_cmd"
    ALIAS_MAPPINGS=(
        "ls:eza"
        "cat:bat"
        "find:fd"
        "grep:rg"
        "du:dust"
        "ps:procs"
        "top:btop"
        "diff:delta"
    )

    # Read the aliases file content once for all tests
    ALIASES_CONTENT="$(cat "${ALIASES_FILE}")"
}

teardown() {
    rm -rf "${TEST_TMPDIR}"
}

# --- Helper Functions ---

# Shuffle an array using Fisher-Yates
_shuffle_array() {
    local -n _arr="$1"
    local i j tmp n=${#_arr[@]}
    for (( i = n - 1; i > 0; i-- )); do
        j=$(( RANDOM % (i + 1) ))
        tmp="${_arr[$i]}"
        _arr[$i]="${_arr[$j]}"
        _arr[$j]="${tmp}"
    done
}

# Extract alias definitions for a given legacy command from the file content
# Returns all alias lines matching "alias <cmd>='...'" or "alias <cmd>=\"...\""
_get_alias_lines() {
    local cmd="$1"
    grep "alias ${cmd}=" <<< "${ALIASES_CONTENT}" || true
}

# Check if any alias line for legacy command contains the modern tool
_alias_resolves_to_modern() {
    local legacy="$1"
    local modern="$2"
    local alias_lines
    alias_lines="$(_get_alias_lines "${legacy}")"

    if [[ -z "${alias_lines}" ]]; then
        return 1
    fi

    # Check that at least one alias line references the modern tool
    if echo "${alias_lines}" | grep -q "${modern}"; then
        return 0
    fi
    return 1
}

# Check that an alias does NOT simply map to itself (the legacy command)
_alias_not_self_referencing() {
    local legacy="$1"
    local alias_lines
    alias_lines="$(_get_alias_lines "${legacy}")"

    if [[ -z "${alias_lines}" ]]; then
        return 1
    fi

    # Check the right-hand side doesn't just point back to the legacy command
    # Pattern: alias ls='ls ...' would be self-referencing
    # We check that the RHS contains something other than just the legacy command
    while IFS= read -r line; do
        # Extract the value after the = sign
        local rhs="${line#*=}"
        # Remove surrounding quotes
        rhs="${rhs#\'}"
        rhs="${rhs%\'}"
        rhs="${rhs#\"}"
        rhs="${rhs%\"}"
        # Get the first word (the actual binary being called)
        local first_word="${rhs%% *}"

        # If the first word IS the legacy command, it's self-referencing
        if [[ "${first_word}" == "${legacy}" ]]; then
            return 1
        fi
    done <<< "${alias_lines}"
    return 0
}

# Check that alias is guarded by a command -v check
_alias_is_guarded() {
    local modern="$1"
    if echo "${ALIASES_CONTENT}" | grep -q "command -v ${modern}"; then
        return 0
    fi
    return 1
}

# =============================================================================
# Property 14: Shell Alias Correctness
# For any defined alias mapping (legacy command → modern replacement), resolving
# the alias in the configured shell shall produce the modern tool's binary path.
# No alias shall resolve to the legacy binary.
#
# **Validates: Requirements 7.5**
# =============================================================================

@test "Property 14: each alias resolves to modern tool, not legacy (20 iterations, randomized)" {
    for i in $(seq 1 20); do
        # Shuffle mappings for randomized order each iteration
        local shuffled=("${ALIAS_MAPPINGS[@]}")
        _shuffle_array shuffled

        for mapping in "${shuffled[@]}"; do
            local legacy="${mapping%%:*}"
            local modern="${mapping#*:}"

            # Verify alias contains the modern command
            if ! _alias_resolves_to_modern "${legacy}" "${modern}"; then
                echo "FAIL iteration $i: alias '${legacy}' does not resolve to '${modern}'"
                echo "  alias lines: $(_get_alias_lines "${legacy}")"
                return 1
            fi

            # Verify alias does NOT resolve to legacy binary itself
            if ! _alias_not_self_referencing "${legacy}"; then
                echo "FAIL iteration $i: alias '${legacy}' is self-referencing (points to legacy binary)"
                echo "  alias lines: $(_get_alias_lines "${legacy}")"
                return 1
            fi
        done
    done
}

@test "Property 14: all required alias mappings are defined in aliases.zsh" {
    for mapping in "${ALIAS_MAPPINGS[@]}"; do
        local legacy="${mapping%%:*}"
        local modern="${mapping#*:}"

        # Check the cached content contains an alias line for the legacy command
        if ! echo "${ALIASES_CONTENT}" | grep -q "alias ${legacy}="; then
            echo "FAIL: no alias definition for '${legacy}' found in aliases.zsh"
            return 1
        fi

        # Check the alias definition references the modern tool
        if ! echo "${ALIASES_CONTENT}" | grep "alias ${legacy}=" | grep -q "${modern}"; then
            echo "FAIL: alias for '${legacy}' does not reference modern tool '${modern}'"
            echo "  found: $(echo "${ALIASES_CONTENT}" | grep "alias ${legacy}=")"
            return 1
        fi
    done
}

@test "Property 14: aliases are guarded by command -v checks (20 iterations, randomized)" {
    for i in $(seq 1 20); do
        local shuffled=("${ALIAS_MAPPINGS[@]}")
        _shuffle_array shuffled

        for mapping in "${shuffled[@]}"; do
            local modern="${mapping#*:}"

            # Each modern tool should have a guard: command -v <tool>
            if ! _alias_is_guarded "${modern}"; then
                echo "FAIL iteration $i: alias for modern tool '${modern}' is not guarded by 'command -v ${modern}'"
                return 1
            fi
        done
    done
}

@test "Property 14: alias right-hand side is never empty (20 iterations, randomized)" {
    for i in $(seq 1 20); do
        local shuffled=("${ALIAS_MAPPINGS[@]}")
        _shuffle_array shuffled

        local mapping="${shuffled[0]}"
        local legacy="${mapping%%:*}"

        local alias_lines
        alias_lines="$(echo "${ALIASES_CONTENT}" | grep "alias ${legacy}=" || true)"

        if [[ -z "${alias_lines}" ]]; then
            echo "FAIL iteration $i: no alias definition found for '${legacy}'"
            return 1
        fi

        # Verify the RHS is non-empty for each alias line
        while IFS= read -r line; do
            [[ -z "${line}" ]] && continue
            local rhs="${line#*=}"
            # Strip quotes
            rhs="${rhs#\'}"
            rhs="${rhs%\'}"
            rhs="${rhs#\"}"
            rhs="${rhs%\"}"

            if [[ -z "${rhs}" || "${rhs}" == " " ]]; then
                echo "FAIL iteration $i: alias '${legacy}' has empty RHS: '${line}'"
                return 1
            fi
        done <<< "${alias_lines}"
    done
}

@test "Property 14: no alias maps legacy command back to itself (20 iterations, randomized)" {
    for i in $(seq 1 20); do
        local shuffled=("${ALIAS_MAPPINGS[@]}")
        _shuffle_array shuffled

        for mapping in "${shuffled[@]}"; do
            local legacy="${mapping%%:*}"
            local modern="${mapping#*:}"

            # Get alias lines from cached content
            local alias_lines
            alias_lines="$(echo "${ALIASES_CONTENT}" | grep "alias ${legacy}=" || true)"

            while IFS= read -r line; do
                [[ -z "${line}" ]] && continue
                local rhs="${line#*=}"
                rhs="${rhs#\'}"
                rhs="${rhs%\'}"
                rhs="${rhs#\"}"
                rhs="${rhs%\"}"
                local first_word="${rhs%% *}"

                # First word must be the modern tool, not the legacy command
                if [[ "${first_word}" == "${legacy}" ]]; then
                    echo "FAIL iteration $i: alias '${legacy}' resolves to itself"
                    echo "  line: ${line}"
                    echo "  expected first word: '${modern}', got: '${first_word}'"
                    return 1
                fi
            done <<< "${alias_lines}"
        done
    done
}

@test "Property 14: modern tools in aliases match expected binary names (20 iterations, randomized)" {
    # Verify that the modern tool referenced in the alias matches the expected binary
    # This catches cases where e.g. 'grep' might alias to 'ag' instead of 'rg'
    for i in $(seq 1 20); do
        local shuffled=("${ALIAS_MAPPINGS[@]}")
        _shuffle_array shuffled

        for mapping in "${shuffled[@]}"; do
            local legacy="${mapping%%:*}"
            local modern="${mapping#*:}"

            # Get the primary alias line (first match) from cached content
            local primary_line
            primary_line="$(echo "${ALIASES_CONTENT}" | grep "alias ${legacy}=" | head -1)"

            if [[ -z "${primary_line}" ]]; then
                echo "FAIL iteration $i: no alias for '${legacy}'"
                return 1
            fi

            # Extract the command from the RHS
            local rhs="${primary_line#*=}"
            rhs="${rhs#\'}"
            rhs="${rhs%\'}"
            rhs="${rhs#\"}"
            rhs="${rhs%\"}"
            local first_word="${rhs%% *}"

            # The first word must be the expected modern tool
            if [[ "${first_word}" != "${modern}" ]]; then
                echo "FAIL iteration $i: alias '${legacy}' points to '${first_word}', expected '${modern}'"
                echo "  line: ${primary_line}"
                return 1
            fi
        done
    done
}
