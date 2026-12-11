#!/usr/bin/env bash

set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
TEST_TIMEOUT="${TEST_TIMEOUT:-120}"
LOG_DIR="${LOG_DIR:-${PROJECT_ROOT}/.godot/ci-logs}"

cd "$PROJECT_ROOT"

mkdir -p "$LOG_DIR"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
    echo "[ERROR] Godot executable not found."
    exit 1
fi

echo "========================================"
echo " Automated Project Validation"
echo "========================================"

echo "[INFO] Godot version:"
"$GODOT_BIN" --version

mapfile -t TESTS < <(
    find tests -type f -name 'test_*.gd' | sort
)

TOTAL="${#TESTS[@]}"
PASSED=0
FAILED=0

if [[ "$TOTAL" -eq 0 ]]; then
    echo "[ERROR] No test suites found."
    exit 1
fi

echo "[INFO] Discovered test suites: $TOTAL"

echo
echo "===== PROJECT IMPORT ====="

if ! timeout 180 "$GODOT_BIN" \
    --headless \
    --path "$PROJECT_ROOT" \
    --editor \
    --import \
    > "$LOG_DIR/import.log" 2>&1; then

    cat "$LOG_DIR/import.log"
    echo "[ERROR] Project import failed."
    exit 1
fi

if grep -nE 'SCRIPT ERROR|ERROR:|\[FAIL\]' \
    "$LOG_DIR/import.log"; then
    echo "[ERROR] Project import reported errors."
    exit 1
fi

echo "[PASS] Project import"

echo
echo "===== AUTOMATED TESTS ====="

for TEST in "${TESTS[@]}"; do

    LOG_NAME="${TEST//\//_}"
    LOG_FILE="$LOG_DIR/${LOG_NAME}.log"

    echo
    echo "[RUN] $TEST"

    if timeout "$TEST_TIMEOUT" "$GODOT_BIN" \
        --headless \
        --path "$PROJECT_ROOT" \
        --script "$TEST" \
        > "$LOG_FILE" 2>&1; then

        if grep -nE 'SCRIPT ERROR|ERROR:|\[FAIL\]' \
            "$LOG_FILE"; then

            echo "[FAIL] $TEST"
            FAILED=$((FAILED + 1))
        else
            echo "[PASS] $TEST"
            PASSED=$((PASSED + 1))
        fi

    else
        cat "$LOG_FILE"
        echo "[FAIL] $TEST"
        FAILED=$((FAILED + 1))
    fi

done

echo
echo "===== HEADLESS STARTUP ====="

STARTUP_STATUS="PASSED"

if ! timeout 120 "$GODOT_BIN" \
    --headless \
    --path "$PROJECT_ROOT" \
    --quit-after 300 \
    > "$LOG_DIR/startup.log" 2>&1; then

    cat "$LOG_DIR/startup.log"
    STARTUP_STATUS="FAILED"

elif grep -nE 'SCRIPT ERROR|ERROR:|\[FAIL\]' \
    "$LOG_DIR/startup.log"; then

    STARTUP_STATUS="FAILED"
fi

echo
echo "========================================"
echo " Validation Summary"
echo "========================================"
echo "Total suites:   $TOTAL"
echo "Passed suites:  $PASSED"
echo "Failed suites:  $FAILED"
echo "Startup:        $STARTUP_STATUS"
echo "Logs:           $LOG_DIR"
echo "========================================"

if [[ "$FAILED" -ne 0 || "$STARTUP_STATUS" != "PASSED" ]]; then
    echo "[FAIL] Project validation failed."
    exit 1
fi

echo "[PASS] Project validation completed."
exit 0
