import argparse
import sys
from pathlib import Path

import bpy


def count_triangles(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--target", required=True, type=int)

    args = parser.parse_args(
        sys.argv[sys.argv.index("--") + 1:]
    )

    source = Path(args.input).expanduser().resolve()
    output = Path(args.output).expanduser().resolve()

    if not source.is_file():
        raise FileNotFoundError(source)

    if output.exists():
        raise FileExistsError(output)

    if args.target <= 0:
        raise ValueError("Target must be positive")

    output.parent.mkdir(parents=True, exist_ok=True)

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

    bpy.ops.import_scene.gltf(filepath=str(source))

    meshes = [
        obj for obj in bpy.context.scene.objects
        if obj.type == "MESH"
    ]

    original = sum(count_triangles(obj) for obj in meshes)

    if original == 0:
        raise RuntimeError("No geometry found")

    ratio = min(1.0, args.target / original)

    print(f"Original triangles: {original}", flush=True)
    print(f"Target triangles: {args.target}", flush=True)
    print(f"Decimation ratio: {ratio:.6f}", flush=True)

    for obj in meshes:
        bpy.context.view_layer.objects.active = obj

        modifier = obj.modifiers.new(
            name="GeometryOptimization",
            type="DECIMATE"
        )

        modifier.decimate_type = "COLLAPSE"
        modifier.ratio = ratio
        modifier.use_collapse_triangulate = True

        print(f"Optimizing: {obj.name}", flush=True)

        bpy.ops.object.modifier_apply(
            modifier=modifier.name
        )

    final = sum(count_triangles(obj) for obj in meshes)
    reduction = (1 - final / original) * 100

    print(f"Final triangles: {final}", flush=True)
    print(f"Reduction: {reduction:.2f}%", flush=True)

    bpy.ops.export_scene.gltf(
        filepath=str(output),
        export_format="GLB"
    )

    print(f"Output: {output}")
    print(f"Size: {output.stat().st_size / 1048576:.2f} MiB")


if __name__ == "__main__":
    main()
