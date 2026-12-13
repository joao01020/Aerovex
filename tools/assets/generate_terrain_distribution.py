import math
import struct
import zlib
from pathlib import Path

SIZE = 512
WORLD_SIZE = 1000.0
OUTPUT = Path(
    "assets/textures/environment/terrain_distribution.png"
)


def fract(value):
    return value - math.floor(value)


def mix(a, b, t):
    return a + (b - a) * t


def hash_value(x, y):
    return fract(
        math.sin(x * 127.1 + y * 311.7) * 43758.5453
    )


def value_noise(x, y):
    ix = math.floor(x)
    iy = math.floor(y)

    fx = fract(x)
    fy = fract(y)

    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)

    return mix(
        mix(
            hash_value(ix, iy),
            hash_value(ix + 1, iy),
            ux
        ),
        mix(
            hash_value(ix, iy + 1),
            hash_value(ix + 1, iy + 1),
            ux
        ),
        uy
    )


def png_chunk(kind, data):
    return (
        struct.pack(">I", len(data))
        + kind
        + data
        + struct.pack(
            ">I",
            zlib.crc32(kind + data) & 0xffffffff
        )
    )


pixels = bytearray()

for y in range(SIZE):
    pixels.append(0)

    z = ((y + 0.5) / SIZE - 0.5) * WORLD_SIZE

    for x in range(SIZE):
        px = ((x + 0.5) / SIZE - 0.5) * WORLD_SIZE

        rock = value_noise(px / 32.0, z / 32.0)

        coast = value_noise(
            px / 18.0 + 37.0,
            z / 18.0 + 19.0
        )

        pixels.extend((
            round(rock * 255),
            round(coast * 255),
            0
        ))

header = struct.pack(
    ">IIBBBBB",
    SIZE, SIZE, 8, 2, 0, 0, 0
)

png = (
    b"\x89PNG\r\n\x1a\n"
    + png_chunk(b"IHDR", header)
    + png_chunk(b"IDAT", zlib.compress(pixels, 9))
    + png_chunk(b"IEND", b"")
)

OUTPUT.parent.mkdir(parents=True, exist_ok=True)
OUTPUT.write_bytes(png)

print(f"Generated: {OUTPUT}")
print(f"Resolution: {SIZE}x{SIZE}")
print(f"File size: {len(png)} bytes")
