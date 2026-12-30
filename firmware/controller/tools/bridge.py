import json
import argparse
import os
import fcntl
import signal
import tempfile
import stat
import socket
import time
import serial
from serial.tools import list_ports

def acquire_instance_lock():
    runtime = os.environ.get("XDG_RUNTIME_DIR")

    if not runtime:
        runtime = tempfile.gettempdir()

    lock_path = os.path.join(
        runtime,
        f"aerovex-controller-{os.getuid()}.lock"
    )

    fd = os.open(
        lock_path,
        os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW,
        0o600
    )

    lock = os.fdopen(fd, "r+")

    if os.fstat(fd).st_uid != os.getuid():
        lock.close()
        raise RuntimeError("Invalid lock owner")

    if not stat.S_ISREG(os.fstat(fd).st_mode):
        lock.close()
        raise RuntimeError("Invalid lock file")

    try:
        fcntl.flock(
            lock,
            fcntl.LOCK_EX | fcntl.LOCK_NB
        )
    except BlockingIOError:
        lock.close()
        return None

    lock.seek(0)
    lock.truncate()
    lock.write(str(os.getpid()))
    lock.flush()

    return lock


def handle_shutdown(signum, frame):
    raise KeyboardInterrupt


def get_process_identity(pid):
    try:
        with open(f"/proc/{pid}/stat", "r") as file:
            fields = file.read().rsplit(")", 1)[1].split()

        if fields[0] == "Z":
            return None

        return fields[19]

    except (OSError, IndexError):
        return None


def parent_is_alive():
    if PARENT_PID is None:
        return True

    return (
        PARENT_IDENTITY is not None
        and get_process_identity(PARENT_PID) == PARENT_IDENTITY
    )


def find_controller():
    for port in list_ports.comports():
        if port.vid == 0x303A and port.pid == 0x1001:
            return port.device

    return None


PARENT_PID = None
PARENT_IDENTITY = None

RECONNECT_INTERVAL = 2.0
BAUD = 115200

HOST = "127.0.0.1"
UDP_PORT = 9876

CENTERS = [1979, 1954, 1941, 1894]
MINIMUMS = [0, 0, 0, 0]
MAXIMUMS = [4095, 4095, 4095, 4095]

DEADZONE = 120

DIRECTIONS = [1, 1, 1, 1]


def normalize(value, index):
    center = CENTERS[index]
    offset = value - center

    if abs(offset) <= DEADZONE:
        return 0.0

    if offset > 0:
        result = (
            (offset - DEADZONE)
            / (MAXIMUMS[index] - center - DEADZONE)
        )
    else:
        result = (
            (offset + DEADZONE)
            / (center - MINIMUMS[index] - DEADZONE)
        )

    return round(
        max(-1.0, min(1.0, result))
        * DIRECTIONS[index],
        4
    )


def forward_telemetry(sock, device):
    latest = None

    for _ in range(32):
        try:
            data, address = sock.recvfrom(512)
        except BlockingIOError:
            break

        if address != (HOST, UDP_PORT):
            continue

        if data.startswith(b"TEL;") and data.endswith(b"\n"):
            latest = data

    if latest is not None:
        device.write(latest)


def main():
    sock = socket.socket(
        socket.AF_INET,
        socket.SOCK_DGRAM
    )

    sock.bind((HOST, 0))
    sock.setblocking(False)

    arm_events = 0
    state = None

    try:
        while parent_is_alive():
            try:
                port = find_controller()

                if port is None:
                    if state != "waiting":
                        print(
                            "[Controller] Waiting for ESP32 connection.",
                            flush=True
                        )

                    state = "waiting"

                    time.sleep(RECONNECT_INTERVAL)
                    continue

                with serial.Serial(
                    port,
                    BAUD,
                    timeout=0.2,
                    write_timeout=0.2,
                    exclusive=True
                ) as device:

                    state = "connected"

                    print(
                        "[Controller] USB connected:",
                        port,
                        flush=True
                    )

                    print(
                        "[Controller] UDP:",
                        HOST,
                        UDP_PORT,
                        flush=True
                    )

                    next_parent_check = time.monotonic()

                    while True:
                        now = time.monotonic()

                        if now >= next_parent_check:
                            if not parent_is_alive():
                                print(
                                    "[Controller] Game closed.",
                                    flush=True
                                )
                                return

                            next_parent_check = now + 1.0

                        forward_telemetry(sock, device)

                        line = device.readline().decode(
                            "utf-8",
                            errors="ignore"
                        ).strip()

                        if not line:
                            continue

                        try:
                            values = list(
                                map(int, line.split(","))
                            )
                        except ValueError:
                            continue

                        if len(values) != 6:
                            continue

                        if not all(
                            0 <= v <= 4095
                            for v in values[:4]
                        ):
                            continue

                        if any(
                            v not in (0, 1)
                            for v in values[4:]
                        ):
                            continue

                        if values[5]:
                            arm_events += 1

                        packet = {
                            "yaw": -normalize(values[1], 1),
                            "throttle": -normalize(values[0], 0),
                            "roll": -normalize(values[3], 3),
                            "pitch": -normalize(values[2], 2),
                            "button": bool(values[4]),
                            "arm_events": arm_events
                        }

                        try:
                            sock.sendto(
                                json.dumps(packet).encode("utf-8"),
                                (HOST, UDP_PORT)
                            )
                        except BlockingIOError:
                            continue

            except (serial.SerialException, OSError) as error:
                if state != "disconnected":
                    print(
                        "[Controller] Connection unavailable:",
                        error,
                        flush=True
                    )

                state = "disconnected"

                time.sleep(RECONNECT_INTERVAL)

    except KeyboardInterrupt:
        print("[Controller] Stopped", flush=True)

    finally:
        sock.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--parent-pid", type=int)
    args = parser.parse_args()

    PARENT_PID = args.parent_pid

    if PARENT_PID is not None:
        PARENT_IDENTITY = get_process_identity(PARENT_PID)

        if not parent_is_alive():
            raise SystemExit(0)

    instance_lock = acquire_instance_lock()

    if instance_lock is None:
        print(
            "[Controller] Bridge already running.",
            flush=True
        )
        raise SystemExit(0)

    signal.signal(signal.SIGTERM, handle_shutdown)
    signal.signal(signal.SIGINT, handle_shutdown)

    try:
        main()
    finally:
        instance_lock.close()

