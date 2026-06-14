#!/usr/bin/env bats
# =============================================================================
# Property-Based Tests: Logger Functions
# Tests: lib/common.sh log_info, log_success, log_warn, log_error
#
# Property 3: Log Timestamp Format — all log lines begin with ISO 8601 in brackets
# Property 4: ANSI Color Severity Mapping — each severity has unique color code
#
# Validates: Requirements 1.4, 1.5
# =============================================================================

# --- Setup / Teardown ---

setup() {
    # Create a temporary state directory so logger doesn't write to real home
    TEST_TMPDIR="$(mktemp -d)"

    # Override HOME so common.sh writes to our temp dir
    export REAL_HOME="${HOME}"
    export HOME="${TEST_TMPDIR}"
    mkdir -p "${HOME}/.local/share/hypr-setup"

    # Source the library under test (it will use our overridden HOME)
    REAL_PROJECT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"
    source "${REAL_PROJECT}/lib/common.sh"

    # Confirm LOG_FILE points to our temp location
    export STATE_DIR="${HOME}/.local/share/hypr-setup"
    export LOG_FILE="${STATE_DIR}/install.log"
}

teardown() {
    rm -rf "${TEST_TMPDIR}"
    export HOME="${REAL_HOME}"
}

# --- Helper: generate random message strings ---

# Generate a random alphanumeric string of variable length (1-80 chars)
# Uses $RANDOM for fast generation without /dev/urandom overhead
_random_message() {
    local length=$(( (RANDOM % 80) + 1 ))
    local chars='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 _-'
    local chars_len=${#chars}
    local result=""
    local i
    for (( i=0; i<length; i++ )); do
        result+="${chars:$(( RANDOM % chars_len )):1}"
    done
    printf '%s\n' "$result"
    return 0
}

# =============================================================================
# Property 3: Log Timestamp Format
# For ANY message string passed to any log function, the output line must start
# with `[` followed by a valid ISO 8601 timestamp `YYYY-MM-DDTHH:MM:SSZ`
# followed by `]`.
#
# The colored terminal output starts with an ANSI escape code before the bracket,
# so we strip ANSI codes before checking the timestamp pattern.
# The plain-text log file output starts directly with the bracket.
#
# **Validates: Requirements 1.4**
# =============================================================================

# Helper to strip ANSI escape sequences from a string
_strip_ansi() {
    # Use sed to remove ANSI escape sequences
    echo "$1" | sed 's/\x1b\[[0-9;]*m//g'
}

@test "Property 3: log_info output starts with ISO 8601 timestamp in brackets (100 iterations)" {
    local iso_regex='^\[[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\]'
    local msg raw_output stripped

    for i in $(seq 1 100); do
        msg="$(_random_message)"
        raw_output="$(log_info "$msg" 2>&1)"
        stripped="$(_strip_ansi "$raw_output")"

        if ! [[ "$stripped" =~ $iso_regex ]]; then
            echo "FAIL iteration $i: output did not match ISO 8601 pattern"
            echo "  message:  '$msg'"
            echo "  stripped: '$stripped'"
            return 1
        fi
    done
}

@test "Property 3: log_success output starts with ISO 8601 timestamp in brackets (100 iterations)" {
    local iso_regex='^\[[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\]'
    local msg raw_output stripped

    for i in $(seq 1 100); do
        msg="$(_random_message)"
        raw_output="$(log_success "$msg" 2>&1)"
        stripped="$(_strip_ansi "$raw_output")"

        if ! [[ "$stripped" =~ $iso_regex ]]; then
            echo "FAIL iteration $i: output did not match ISO 8601 pattern"
            echo "  message:  '$msg'"
            echo "  stripped: '$stripped'"
            return 1
        fi
    done
}

@test "Property 3: log_warn output starts with ISO 8601 timestamp in brackets (100 iterations)" {
    local iso_regex='^\[[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\]'
    local msg raw_output stripped

    for i in $(seq 1 100); do
        msg="$(_random_message)"
        raw_output="$(log_warn "$msg" 2>&1)"
        stripped="$(_strip_ansi "$raw_output")"

        if ! [[ "$stripped" =~ $iso_regex ]]; then
            echo "FAIL iteration $i: output did not match ISO 8601 pattern"
            echo "  message:  '$msg'"
            echo "  stripped: '$stripped'"
            return 1
        fi
    done
}

@test "Property 3: log_error output starts with ISO 8601 timestamp in brackets (100 iterations)" {
    local iso_regex='^\[[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\]'
    local msg raw_output stripped

    for i in $(seq 1 100); do
        msg="$(_random_message)"
        raw_output="$(log_error "$msg" 2>&1)"
        stripped="$(_strip_ansi "$raw_output")"

        if ! [[ "$stripped" =~ $iso_regex ]]; then
            echo "FAIL iteration $i: output did not match ISO 8601 pattern"
            echo "  message:  '$msg'"
            echo "  stripped: '$stripped'"
            return 1
        fi
    done
}

@test "Property 3: log file entries start with ISO 8601 timestamp in brackets (100 iterations)" {
    local iso_regex='^\[[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\]'
    local msg

    for i in $(seq 1 100); do
        msg="$(_random_message)"
        # Rotate through all 4 log functions
        case $(( i % 4 )) in
            0) log_info "$msg" 2>/dev/null ;;
            1) log_success "$msg" 2>/dev/null ;;
            2) log_warn "$msg" 2>/dev/null ;;
            3) log_error "$msg" 2>/dev/null ;;
        esac
    done

    # Verify every line in the log file matches the pattern
    local line_num=0
    local line
    while IFS= read -r line; do
        line_num=$((line_num + 1))
        if ! [[ "$line" =~ $iso_regex ]]; then
            echo "FAIL at log file line $line_num: did not match ISO 8601 pattern"
            echo "  line: '$line'"
            return 1
        fi
    done < "${LOG_FILE}"

    # Ensure we actually wrote lines
    [[ $line_num -ge 100 ]]
}

@test "Property 3: empty message still produces valid timestamp" {
    local iso_regex='^\[[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\]'

    local output stripped

    output="$(log_info "" 2>&1)"
    stripped="$(_strip_ansi "$output")"
    [[ "$stripped" =~ $iso_regex ]]

    output="$(log_success "" 2>&1)"
    stripped="$(_strip_ansi "$output")"
    [[ "$stripped" =~ $iso_regex ]]

    output="$(log_warn "" 2>&1)"
    stripped="$(_strip_ansi "$output")"
    [[ "$stripped" =~ $iso_regex ]]

    output="$(log_error "" 2>&1)"
    stripped="$(_strip_ansi "$output")"
    [[ "$stripped" =~ $iso_regex ]]
}

@test "Property 3: special characters in message do not break timestamp format" {
    local iso_regex='^\[[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\]'

    local special_msgs=(
        'backticks here'
        'dollar sign $VAR'
        'tabs	and	spaces'
        'forward/slashes/path'
        'double "quotes" inside'
        'bang! at! hash#'
        'unicode cafe naive resume'
        'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
    )

    for msg in "${special_msgs[@]}"; do
        local output stripped
        output="$(log_info "$msg" 2>&1)"
        stripped="$(_strip_ansi "$output")"
        if ! [[ "$stripped" =~ $iso_regex ]]; then
            echo "FAIL: special message broke timestamp format"
            echo "  message:  '$msg'"
            echo "  stripped: '$stripped'"
            return 1
        fi
    done
}

# =============================================================================
# Property 4: ANSI Color Severity Mapping
# For ANY severity level, the ANSI escape code in the output must be unique to
# that level:
#   info    → \033[0;34m (blue)
#   success → \033[0;32m (green)
#   warn    → \033[0;33m (yellow)
#   error   → \033[0;31m (red)
# No two levels share a color code.
#
# **Validates: Requirements 1.5**
# =============================================================================

@test "Property 4: log_info uses blue ANSI code (\\033[0;34m) for 100 random messages" {
    local expected_color=$'\033[0;34m'
    local msg output

    for i in $(seq 1 100); do
        msg="$(_random_message)"
        output="$(log_info "$msg" 2>&1)"

        if [[ "$output" != *"${expected_color}"* ]]; then
            echo "FAIL iteration $i: log_info output missing blue color code"
            echo "  message: '$msg'"
            return 1
        fi
    done
}

@test "Property 4: log_success uses green ANSI code (\\033[0;32m) for 100 random messages" {
    local expected_color=$'\033[0;32m'
    local msg output

    for i in $(seq 1 100); do
        msg="$(_random_message)"
        output="$(log_success "$msg" 2>&1)"

        if [[ "$output" != *"${expected_color}"* ]]; then
            echo "FAIL iteration $i: log_success output missing green color code"
            echo "  message: '$msg'"
            return 1
        fi
    done
}

@test "Property 4: log_warn uses yellow ANSI code (\\033[0;33m) for 100 random messages" {
    local expected_color=$'\033[0;33m'
    local msg output

    for i in $(seq 1 100); do
        msg="$(_random_message)"
        output="$(log_warn "$msg" 2>&1)"

        if [[ "$output" != *"${expected_color}"* ]]; then
            echo "FAIL iteration $i: log_warn output missing yellow color code"
            echo "  message: '$msg'"
            return 1
        fi
    done
}

@test "Property 4: log_error uses red ANSI code (\\033[0;31m) for 100 random messages" {
    local expected_color=$'\033[0;31m'
    local msg output

    for i in $(seq 1 100); do
        msg="$(_random_message)"
        output="$(log_error "$msg" 2>&1)"

        if [[ "$output" != *"${expected_color}"* ]]; then
            echo "FAIL iteration $i: log_error output missing red color code"
            echo "  message: '$msg'"
            return 1
        fi
    done
}

@test "Property 4: all four severity levels have unique color codes" {
    # Extract color codes used by each function
    local info_output success_output warn_output error_output

    info_output="$(log_info "test" 2>&1)"
    success_output="$(log_success "test" 2>&1)"
    warn_output="$(log_warn "test" 2>&1)"
    error_output="$(log_error "test" 2>&1)"

    # Verify expected colors are present
    local blue=$'\033[0;34m'
    local green=$'\033[0;32m'
    local yellow=$'\033[0;33m'
    local red=$'\033[0;31m'

    [[ "$info_output" == *"${blue}"* ]]
    [[ "$success_output" == *"${green}"* ]]
    [[ "$warn_output" == *"${yellow}"* ]]
    [[ "$error_output" == *"${red}"* ]]

    # Verify uniqueness: each function uses ONLY its assigned color, not others
    # info should NOT contain green, yellow, or red
    [[ "$info_output" != *"${green}"* ]]
    [[ "$info_output" != *"${yellow}"* ]]
    [[ "$info_output" != *"${red}"* ]]

    # success should NOT contain blue, yellow, or red
    [[ "$success_output" != *"${blue}"* ]]
    [[ "$success_output" != *"${yellow}"* ]]
    [[ "$success_output" != *"${red}"* ]]

    # warn should NOT contain blue, green, or red
    [[ "$warn_output" != *"${blue}"* ]]
    [[ "$warn_output" != *"${green}"* ]]
    [[ "$warn_output" != *"${red}"* ]]

    # error should NOT contain blue, green, or yellow
    [[ "$error_output" != *"${blue}"* ]]
    [[ "$error_output" != *"${green}"* ]]
    [[ "$error_output" != *"${yellow}"* ]]
}

@test "Property 4: color reset code appears at end of every colored log line" {
    local reset=$'\033[0m'
    local msg output

    for i in $(seq 1 100); do
        msg="$(_random_message)"

        case $(( i % 4 )) in
            0) output="$(log_info "$msg" 2>&1)" ;;
            1) output="$(log_success "$msg" 2>&1)" ;;
            2) output="$(log_warn "$msg" 2>&1)" ;;
            3) output="$(log_error "$msg" 2>&1)" ;;
        esac

        if [[ "$output" != *"${reset}" ]]; then
            echo "FAIL iteration $i: output missing COLOR_RESET at end"
            echo "  output: '$output'"
            return 1
        fi
    done
}

@test "Property 4: log file (plain text) contains NO ANSI escape codes" {
    local msg

    for i in $(seq 1 100); do
        msg="$(_random_message)"
        case $(( i % 4 )) in
            0) log_info "$msg" 2>/dev/null ;;
            1) log_success "$msg" 2>/dev/null ;;
            2) log_warn "$msg" 2>/dev/null ;;
            3) log_error "$msg" 2>/dev/null ;;
        esac
    done

    # Check that NO line in the log file contains ANSI escape sequences
    # Use grep with escape character literal
    if grep -P '\x1b\[' "${LOG_FILE}" >/dev/null 2>&1; then
        echo "FAIL: found ANSI escape codes in plain-text log file"
        grep -Pn '\x1b\[' "${LOG_FILE}" | head -5
        return 1
    fi

    # Ensure we actually wrote lines
    local line_count
    line_count="$(wc -l < "${LOG_FILE}")"
    [[ $line_count -ge 100 ]]
}
