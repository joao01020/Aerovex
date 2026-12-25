import serial

PORT = "/dev/ttyACM0"
BAUD = 115200

names = ["Yaw", "Throttle", "Roll", "Pitch"]
centers = [1979, 1954, 1941, 1894]

minimums = [4095] * 4
maximums = [0] * 4

arm_events = 0

with serial.Serial(PORT, BAUD, timeout=1) as device:
    try:
        while True:
            line = device.readline().decode(
                "utf-8", errors="ignore"
            ).strip()

            try:
                values = list(map(int, line.split(",")))
            except ValueError:
                continue

            if len(values) != 6:
                continue

            if not all(0 <= v <= 4095 for v in values[:4]):
                continue

            if any(v not in (0, 1) for v in values[4:]):
                continue

            for i in range(4):
                minimums[i] = min(minimums[i], values[i])
                maximums[i] = max(maximums[i], values[i])

            if values[5] == 1:
                arm_events += 1

            print("\033[2J\033[H", end="")
            print("CONTROLLER DIAGNOSTICS")
            print("=" * 55)

            for i, name in enumerate(names):
                print(
                    f"{name:10} | "
                    f"RAW: {values[i]:4} | "
                    f"MIN: {minimums[i]:4} | "
                    f"MAX: {maximums[i]:4}"
                )

            print("=" * 55)
            print("Button:", "PRESSED" if values[4] else "RELEASED")
            print("Arm/disarm events:", arm_events)
            print("\nCtrl+C to exit", flush=True)

    except KeyboardInterrupt:
        print("\nFinal calibration:")
        for i, name in enumerate(names):
            print(
                f"{name}: min={minimums[i]}, "
                f"center={centers[i]}, max={maximums[i]}"
            )
        print("Arm/disarm events:", arm_events)
