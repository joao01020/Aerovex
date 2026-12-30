import argparse
import math
import sys
from collections import defaultdict
from pathlib import Path

import bpy
import bmesh


def reduce_faces(obj, target):
    bm = bmesh.new()
    bm.from_mesh(obj.data)

    original = len(bm.faces)

    if original <= target:
        bm.free()
        return original

    groups = defaultdict(list)

    for face in bm.faces:
        center = face.calc_center_median()

        cell = (
            math.floor(center.x),
            math.floor(center.y),
            math.floor(center.z)
        )

        groups[cell].append(face)

    ranked = []

    for faces in groups.values():
        faces.sort(
            key=lambda face: face.calc_area(),
            reverse=True
        )

        for index, face in enumerate(faces):
            ranked.append((index, -face.calc_area(), face))

    ranked.sort(key=lambda item: (item[0], item[1]))

    selected = {
        item[2] for item in ranked[:target]
    }

    removed = [
        face for face in bm.faces
        if face not in selected
    ]

    bmesh.ops.delete(
        bm,
        geom=removed,
        context="FACES"
    )

    bm.to_mesh(obj.data)
    bm.free()

    obj.data.update()
    obj.data.calc_loop_triangles()

    return len(obj.data.loop_triangles)


def reduce_trunk(obj, target):
    obj.data.calc_loop_triangles()
    original = len(obj.data.loop_triangles)

    if original <= target:
        return original

    bpy.context.view_layer.objects.active = obj

    modifier = obj.modifiers.new(
        "TrunkOptimization",
        "DECIMATE"
    )

    modifier.ratio = target / original
    modifier.use_collapse_triangulate = True

    bpy.ops.object.modifier_apply(
        modifier=modifier.name
    )

    obj.data.calc_loop_triangles()

    return len(obj.data.loop_triangles)


def main():
    parser = argparse.ArgumentParser()

    parser.add_argument("--input", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--trunk", type=int, default=2000)
    parser.add_argument("--branches", type=int, default=5000)
    parser.add_argument("--leaves", type=int, default=8000)

    args = parser.parse_args(
        sys.argv[sys.argv.index("--") + 1:]
    )

    source = Path(args.input).expanduser().resolve()
    output = Path(args.output).expanduser().resolve()

    if not source.is_file():
        raise FileNotFoundError(source)

    if output.exists():
        raise FileExistsError(output)

    targets = {
        "trunk": args.trunk,
        "branches": args.branches,
        "leaves": args.leaves
    }

    if any(value <= 0 for value in targets.values()):
        raise ValueError("Targets must be positive")

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

    bpy.ops.import_scene.gltf(filepath=str(source))

    total = 0

    for component, target in targets.items():
        obj = bpy.data.objects.get(f"tree_{component}")

        if obj is None or obj.type != "MESH":
            raise RuntimeError(
                f"Missing component: {component}"
            )

        obj.data.calc_loop_triangles()
        before = len(obj.data.loop_triangles)

        if component == "trunk":
            after = reduce_trunk(obj, target)
        else:
            after = reduce_faces(obj, target)

        total += after

        print(
            f"{component}: {before} -> {after}",
            flush=True
        )

    print(f"Final triangles: {total}")

    output.parent.mkdir(
        parents=True,
        exist_ok=True
    )

    bpy.ops.export_scene.gltf(
        filepath=str(output),
        export_format="GLB"
    )

    print(f"Output: {output}")
    print(
        f"Size: {output.stat().st_size / 1048576:.2f} MiB"
    )


if __name__ == "__main__":
    main()
