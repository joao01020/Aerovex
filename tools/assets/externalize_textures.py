"""Externalize GLB textures without changing mesh geometry."""

import argparse
import hashlib
import json
import struct
from pathlib import Path


JSON_CHUNK = 0x4E4F534A
BIN_CHUNK = 0x004E4942

EXTENSIONS = {
    "image/jpeg": ".jpg",
    "image/png": ".png",
    "image/webp": ".webp",
}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def align(data, padding=b"\x00"):
    return data + padding * ((-len(data)) % 4)


def read_glb(path):
    data = path.read_bytes()

    magic, version, length = struct.unpack_from("<4sII", data)

    if magic != b"glTF" or version != 2 or length != len(data):
        raise ValueError("Invalid GLB header")

    chunks = {}
    offset = 12

    while offset < length:
        size, kind = struct.unpack_from("<II", data, offset)
        offset += 8

        if kind in chunks or offset + size > length:
            raise ValueError("Invalid GLB chunk")

        chunks[kind] = data[offset:offset + size]
        offset += size

    if set(chunks) != {JSON_CHUNK, BIN_CHUNK}:
        raise ValueError("Unsupported GLB chunk layout")

    return json.loads(chunks[JSON_CHUNK]), chunks[BIN_CHUNK]


def write_glb(path, document, binary):
    json_data = align(
        json.dumps(
            document,
            separators=(",", ":"),
            ensure_ascii=False
        ).encode("utf-8"),
        b" "
    )

    binary = align(binary)

    chunks = (
        struct.pack("<II", len(json_data), JSON_CHUNK)
        + json_data
        + struct.pack("<II", len(binary), BIN_CHUNK)
        + binary
    )

    header = struct.pack(
        "<4sII", b"glTF", 2, 12 + len(chunks)
    )

    with path.open("xb") as file:
        file.write(header + chunks)


def externalize(source, output):
    if output.exists():
        raise FileExistsError(output)

    document, binary = read_glb(source)

    supported_extensions = {
        "KHR_materials_specular",
        "KHR_materials_ior",
    }

    used_extensions = (
        set(document.get("extensionsUsed", []))
        | set(document.get("extensionsRequired", []))
    )

    unsupported = used_extensions - supported_extensions

    if unsupported:
        raise ValueError(
            "Unsupported GLB extensions: "
            + ", ".join(sorted(unsupported))
        )

    buffers = document.get("buffers", [])

    if len(buffers) != 1 or "uri" in buffers[0]:
        raise ValueError("Expected one embedded buffer")

    views = document.get("bufferViews", [])
    images = document.get("images", [])

    texture_views = set()

    for image in images:
        if "bufferView" not in image:
            raise ValueError("Expected embedded images")

        texture_views.add(image["bufferView"])

    for accessor in document.get("accessors", []):
        references = [accessor.get("bufferView")]

        sparse = accessor.get("sparse", {})

        for key in ("indices", "values"):
            references.append(
                sparse.get(key, {}).get("bufferView")
            )

        if any(ref in texture_views for ref in references):
            raise ValueError("Image buffer is used by an accessor")

    for view in views:
        start = view.get("byteOffset", 0)
        end = start + view["byteLength"]

        if view["buffer"] != 0 or start < 0 or end > len(binary):
            raise ValueError("Invalid buffer view")

    texture_dir = output.parent / "textures"
    texture_dir.mkdir(parents=True, exist_ok=True)

    for image in images:
        index = image.pop("bufferView")
        view = views[index]

        start = view.get("byteOffset", 0)
        end = start + view["byteLength"]

        content = binary[start:end]

        extension = EXTENSIONS[image["mimeType"]]
        name = image.get("name", digest(content))

        if Path(name).name != name or name in ("", ".", ".."):
            raise ValueError("Invalid image name")

        filename = name + extension
        destination = texture_dir / filename

        if destination.exists():
            if digest(destination.read_bytes()) != digest(content):
                raise ValueError(
                    f"Texture mismatch: {filename}"
                )

            print(f"[REUSE] {filename}")
        else:
            destination.write_bytes(content)
            print(f"[EXTRACT] {filename}")

        image["uri"] = "textures/" + filename

    new_binary = bytearray()

    # Preserve bufferView indices and repack non-image data.
    for index, view in enumerate(views):
        new_binary.extend(
            b"\x00" * ((-len(new_binary)) % 4)
        )

        if index in texture_views:
            view["byteOffset"] = len(new_binary)
            view["byteLength"] = 1
            new_binary.append(0)
            continue

        start = view.get("byteOffset", 0)
        end = start + view["byteLength"]

        view["byteOffset"] = len(new_binary)

        new_binary.extend(binary[start:end])

    document["buffers"][0]["byteLength"] = len(new_binary)

    write_glb(output, document, bytes(new_binary))

    original = source.stat().st_size
    optimized = output.stat().st_size

    print(f"[SOURCE] {original / 1048576:.2f} MiB")
    print(f"[OUTPUT] {optimized / 1048576:.2f} MiB")
    print(f"[REDUCTION] {(1 - optimized / original) * 100:.2f}%")
    print(f"[SUCCESS] {output}")


def main():
    parser = argparse.ArgumentParser()

    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)

    args = parser.parse_args()

    externalize(args.input, args.output)


if __name__ == "__main__":
    main()
