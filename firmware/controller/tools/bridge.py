import json
import socket
import time
import serial
from serial.tools import list_ports

def find_controller():
    for port in list_ports.comports():
        if port.vid == 0x303A and port.pid == 0x1001:
            return port.device

    return None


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
        while True:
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
                    write_timeout=0.2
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

                    while True:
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
    main()
