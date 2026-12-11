#!/usr/bin/env python3

import os
import platform
import re
import shutil
import subprocess
import sys
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[2]

GODOT_BIN = os.environ.get("GODOT_BIN", "godot")

TEST_TIMEOUT = int(os.environ.get("TEST_TIMEOUT", "120"))

LOG_DIR = Path(
    os.environ.get(
        "LOG_DIR",
        str(PROJECT_ROOT / ".godot" / "ci-logs"),
    )
).resolve()

ERROR_PATTERN = re.compile(
    r"SCRIPT ERROR|ERROR:|\[FAIL\]"
)


def run_validation(arguments, log_name, timeout):
    log_file = LOG_DIR / log_name

    command = [
        GODOT_BIN,
        "--headless",
        "--path",
        str(PROJECT_ROOT),
        *arguments,
    ]

    try:
        with log_file.open("wb") as output:
            result = subprocess.run(
                command,
                cwd=PROJECT_ROOT,
                stdout=output,
                stderr=subprocess.STDOUT,
                timeout=timeout,
                check=False,
            )

    except subprocess.TimeoutExpired:
        print(f"[ERROR] Execution timed out: {log_name}")
        return False

    except OSError as error:
        print(f"[ERROR] Execution failed: {error}")
        return False

    content = log_file.read_text(
        encoding="utf-8",
        errors="replace",
    )

    if result.returncode != 0:
        print(content)
        print(f"[ERROR] Exit status: {result.returncode}")
        return False

    errors = [
        (number, line)
        for number, line in enumerate(
            content.splitlines(), start=1
        )
        if ERROR_PATTERN.search(line)
    ]

    if errors:
        for number, line in errors:
            print(f"{log_name}:{number}: {line}")

        return False

    return True


def main():
    LOG_DIR.mkdir(parents=True, exist_ok=True)

    if shutil.which(GODOT_BIN) is None:
        print("[ERROR] Godot executable not found.")
        return 1

    print("=" * 48)
    print(" Automated Project Validation")
    print("=" * 48)

    print(f"[INFO] Platform: {platform.system()}")
    print(f"[INFO] Architecture: {platform.machine()}")
    print(f"[INFO] Python: {platform.python_version()}")

    try:
        version = subprocess.run(
            [GODOT_BIN, "--version"],
            capture_output=True,
            text=True,
            timeout=30,
            check=True,
        )

    except (OSError, subprocess.SubprocessError) as error:
        print(f"[ERROR] Godot version check failed: {error}")
        return 1

    print(f"[INFO] Godot: {version.stdout.strip()}")

    tests = sorted(
        (PROJECT_ROOT / "tests").rglob("test_*.gd")
    )

    total = len(tests)
    passed = 0
    failed = 0

    if total == 0:
        print("[ERROR] No test suites found.")
        return 1

    print(f"[INFO] Discovered test suites: {total}")

    print("\n===== PROJECT IMPORT =====")

    if not run_validation(
        ["--editor", "--import"],
        "import.log",
        180,
    ):
        print("[FAIL] Project import")
        return 1

    print("[PASS] Project import")

    print("\n===== AUTOMATED TESTS =====")

    for test in tests:
        relative_path = test.relative_to(
            PROJECT_ROOT
        ).as_posix()

        log_name = relative_path.replace("/", "_") + ".log"

        print(f"\n[RUN] {relative_path}", flush=True)

        success = run_validation(
            ["--script", relative_path],
            log_name,
            TEST_TIMEOUT,
        )

        if success:
            passed += 1
            print(f"[PASS] {relative_path}")
        else:
            failed += 1
            print(f"[FAIL] {relative_path}")

    print("\n===== HEADLESS STARTUP =====")

    startup_success = run_validation(
        ["--quit-after", "300"],
        "startup.log",
        120,
    )

    startup_status = (
        "PASSED" if startup_success else "FAILED"
    )

    print("\n" + "=" * 48)
    print(" Validation Summary")
    print("=" * 48)
    print(f"Platform:       {platform.system()}")
    print(f"Architecture:   {platform.machine()}")
    print(f"Total suites:   {total}")
    print(f"Passed suites:  {passed}")
    print(f"Failed suites:  {failed}")
    print(f"Startup:        {startup_status}")
    print(f"Logs:           {LOG_DIR}")
    print("=" * 48)

    if failed != 0 or not startup_success:
        print("[FAIL] Project validation failed.")
        return 1

    print("[PASS] Project validation completed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
