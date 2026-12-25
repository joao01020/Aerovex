import json
import socket
import serial
from serial.tools import list_ports

def find_controller():
    for port in list_ports.comports():
        if port.vid == 0x303A and port.pid == 0x1001:
            return port.device

    raise SystemExit(
        "[Controle] ESP32 nao encontrado."
    )


PORT = find_controller()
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
        print(latest.decode().strip(), flush=True)


def main():
    sock = socket.socket(
        socket.AF_INET,
        socket.SOCK_DGRAM
    )

    sock.setblocking(False)

    arm_events = 0

    print("[Controller] Connecting to", PORT)

    try:
        with serial.Serial(
            PORT, BAUD, timeout=0.2
        ) as device:

            print("[Controller] USB connected")
            print("[Controller] UDP:", HOST, UDP_PORT)

            while True:
                forward_telemetry(sock, device)
                line = device.readline().decode(
                    "utf-8", errors="ignore"
                ).strip()

                try:
                    values = list(map(int, line.split(",")))
                except ValueError:
                    continue

                if len(values) != 6:
                    continue

                if not all(
                    0 <= v <= 4095 for v in values[:4]
                ):
                    continue

                if any(v not in (0, 1) for v in values[4:]):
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

                sock.sendto(
                    json.dumps(packet).encode("utf-8"),
                    (HOST, UDP_PORT)
                )

    except KeyboardInterrupt:
        print("\n[Controller] Stopped")

    except serial.SerialException as error:
        print("[Controller] Serial error:", error)

    finally:
        sock.close()


if __name__ == "__main__":
    main()
