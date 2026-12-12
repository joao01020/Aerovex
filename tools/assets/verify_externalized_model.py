"""Verify geometry and material integrity after texture externalization."""

import argparse
import copy
from pathlib import Path

from externalize_textures import read_glb, digest


def require(condition, message):
    if not condition:
        raise ValueError(message)


def view_data(document, binary, index):
    view = document["bufferViews"][index]

    start = view.get("byteOffset", 0)
    end = start + view["byteLength"]

    require(
        0 <= start <= end <= len(binary),
        "Invalid buffer view bounds"
    )

    return binary[start:end]


def count_triangles(document):
    total = 0

    for mesh in document.get("meshes", []):
        for primitive in mesh.get("primitives", []):
            mode = primitive.get("mode", 4)

            require(mode == 4, "Unsupported primitive mode")

            index = primitive.get("indices")

            if index is None:
                index = primitive["attributes"]["POSITION"]

            count = document["accessors"][index]["count"]

            require(count % 3 == 0, "Invalid triangle count")

            total += count // 3

    return total


def verify(source, output):
    original, original_binary = read_glb(source)
    optimized, optimized_binary = read_glb(output)

    original_images = original.get("images", [])
    optimized_images = optimized.get("images", [])

    require(
        len(original_images) == len(optimized_images),
        "Image count mismatch"
    )

    image_views = set()

    for before, after in zip(original_images, optimized_images):
        index = before["bufferView"]
        image_views.add(index)

        embedded = view_data(
            original, original_binary, index
        )

        texture = output.parent / after["uri"]

        require(texture.is_file(), f"Missing texture: {texture}")

        require(
            digest(embedded) == digest(texture.read_bytes()),
            f"Texture mismatch: {texture.name}"
        )

        expected = copy.deepcopy(before)
        expected.pop("bufferView")
        expected["uri"] = after["uri"]

        require(expected == after, "Image metadata changed")

        print(f"[PASS] Texture: {texture.name}")

    original_views = original.get("bufferViews", [])
    optimized_views = optimized.get("bufferViews", [])

    require(
        len(original_views) == len(optimized_views),
        "Buffer view count mismatch"
    )

    verified_views = 0

    for index in range(len(original_views)):
        if index in image_views:
            continue

        before = view_data(
            original, original_binary, index
        )

        after = view_data(
            optimized, optimized_binary, index
        )

        require(
            before == after,
            f"Binary data changed: bufferView {index}"
        )

        before_metadata = copy.deepcopy(original_views[index])
        after_metadata = copy.deepcopy(optimized_views[index])

        before_metadata.pop("byteOffset", None)
        after_metadata.pop("byteOffset", None)

        require(
            before_metadata == after_metadata,
            f"Buffer metadata changed: {index}"
        )

        verified_views += 1

    print(f"[PASS] Binary buffer views: {verified_views}")

    ignored = {"buffers", "bufferViews", "images"}

    original_structure = {
        key: value
        for key, value in original.items()
        if key not in ignored
    }

    optimized_structure = {
        key: value
        for key, value in optimized.items()
        if key not in ignored
    }

    require(
        original_structure == optimized_structure,
        "GLTF structure changed"
    )

    print("[PASS] Materials and extensions")
    print("[PASS] Meshes and accessors")
    print("[PASS] Nodes and transformations")
    print("[PASS] GLTF document structure")

    before_count = count_triangles(original)
    after_count = count_triangles(optimized)

    require(
        before_count == after_count,
        "Triangle count mismatch"
    )

    print(f"[PASS] Triangles: {before_count}")
    print(f"[SUCCESS] {output.name}")


def main():
    parser = argparse.ArgumentParser()

    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)

    args = parser.parse_args()

    verify(args.source, args.output)


if __name__ == "__main__":
    main()
