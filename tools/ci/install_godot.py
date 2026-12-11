#!/usr/bin/env python3

import hashlib
import os
import platform
import shutil
import subprocess
import sys
import urllib.request
import zipfile
from pathlib import Path


VERSION = "4.7.2"
EXPECTED_VERSION = "4.7.2.stable.official.ed1daf0bf"

PLATFORMS = {
    "Linux": {
        "asset": "linux.x86_64.zip",
        "sha256": "cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4",
        "binary": "Godot_v4.7.2-stable_linux.x86_64",
    },
    "Windows": {
        "asset": "win64.exe.zip",
        "sha256": "731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953",
        "binary": "Godot_v4.7.2-stable_win64_console.exe",
    },
    "Darwin": {
        "asset": "macos.universal.zip",
        "sha256": "c58a24e31d720be9d62f60cb5627c4e695fb72f21b0cfe1bc9ccaa9a3b3ba63e",
        "binary": "Godot.app/Contents/MacOS/Godot",
    },
}


def main():
    system = platform.system()

    if system not in PLATFORMS:
        raise RuntimeError(f"Unsupported platform: {system}")

    config = PLATFORMS[system]

    install_dir = (
        Path(os.environ["RUNNER_TEMP"]) / "godot"
    ).resolve()

    install_dir.mkdir(parents=True, exist_ok=True)

    archive_name = (
        f"Godot_v{VERSION}-stable_{config['asset']}"
    )

    archive = install_dir / archive_name

    url = (
        "https://github.com/godotengine/godot-builds/"
        f"releases/download/{VERSION}-stable/{archive_name}"
    )

    print(f"[INFO] Platform: {system}")
    print(f"[INFO] Architecture: {platform.machine()}")
    print(f"[INFO] Downloading: {archive_name}", flush=True)

    request = urllib.request.Request(
        url,
        headers={"User-Agent": "Godot-CI-Installer"},
    )

    with urllib.request.urlopen(
        request, timeout=120
    ) as response:
        with archive.open("wb") as output:
            shutil.copyfileobj(response, output)

    with archive.open("rb") as source:
        digest = hashlib.file_digest(
            source, "sha256"
        ).hexdigest()

    if digest != config["sha256"]:
        raise RuntimeError(
            f"SHA-256 mismatch: {digest}"
        )

    print("[PASS] SHA-256 verification")

    if system == "Darwin":
        subprocess.run(
            ["ditto", "-x", "-k", str(archive), str(install_dir)],
            check=True,
            timeout=120,
        )
    else:
        with zipfile.ZipFile(archive) as source:
            source.extractall(install_dir)

    binary = install_dir / config["binary"]

    if not binary.is_file():
        raise RuntimeError(
            f"Godot executable not found: {binary}"
        )

    if system != "Windows":
        binary.chmod(binary.stat().st_mode | 0o111)

    result = subprocess.run(
        [str(binary), "--version"],
        capture_output=True,
        text=True,
        timeout=30,
        check=True,
    )

    actual_version = result.stdout.strip()

    print(f"[INFO] Expected: {EXPECTED_VERSION}")
    print(f"[INFO] Installed: {actual_version}")

    if actual_version != EXPECTED_VERSION:
        raise RuntimeError("Unexpected Godot version")

    with open(
        os.environ["GITHUB_ENV"],
        "a",
        encoding="utf-8",
    ) as output:
        output.write(f"GODOT_BIN={binary}\n")

    print("[PASS] Godot installation completed")

    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as error:
        print(f"[ERROR] {error}", file=sys.stderr)
        sys.exit(1)
