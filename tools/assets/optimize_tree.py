import argparse
import sys
from pathlib import Path

import bpy


def count_triangles(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def separate_materials(obj):
    bpy.ops.object.select_all(action="DESELECT")

    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")


def identify_component(obj):
    for material in obj.data.materials:
        if material is None:
            continue

        name = material.name.lower()

        for component in ("trunk", "branches", "leaves"):
            if component in name:
                return component

    raise RuntimeError(
        f"Unknown tree component: {obj.name}"
    )


def optimize_component(obj, target):
    original = count_triangles(obj)

    if original <= target:
        return original

    bpy.ops.object.select_all(action="DESELECT")

    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    modifier = obj.modifiers.new(
        name="ComponentOptimization",
        type="DECIMATE"
    )

    modifier.decimate_type = "COLLAPSE"
    modifier.ratio = target / original
    modifier.use_collapse_triangulate = True

    bpy.ops.object.modifier_apply(
        modifier=modifier.name
    )

    return count_triangles(obj)


def main():
    parser = argparse.ArgumentParser()

    parser.add_argument("--input", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--trunk", type=int, default=15000)
    parser.add_argument("--branches", type=int, default=25000)
    parser.add_argument("--leaves", type=int, default=60000)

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

    if any(target <= 0 for target in targets.values()):
        raise ValueError("Targets must be positive")

    output.parent.mkdir(parents=True, exist_ok=True)

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

    bpy.ops.import_scene.gltf(filepath=str(source))

    meshes = [
        obj for obj in bpy.context.scene.objects
        if obj.type == "MESH"
    ]

    if not meshes:
        raise RuntimeError("No geometry found")

    original = sum(count_triangles(obj) for obj in meshes)

    print("\n===== SEPARATING MATERIALS =====", flush=True)

    for obj in meshes:
        separate_materials(obj)

    components = [
        obj for obj in bpy.context.scene.objects
        if obj.type == "MESH"
    ]

    identified = [
        (obj, identify_component(obj))
        for obj in components
    ]

    names = [component for _, component in identified]

    if sorted(names) != sorted(targets):
        raise RuntimeError(
            f"Unexpected component layout: {names}"
        )

    print("\n===== COMPONENT OPTIMIZATION =====", flush=True)

    total = 0

    for obj, component in identified:
        obj.name = f"tree_{component}"

        before = count_triangles(obj)
        target = targets[component]

        print(f"\nComponent: {component}", flush=True)
        print(f"Original: {before}", flush=True)
        print(f"Target: {target}", flush=True)

        after = optimize_component(obj, target)
        total += after

        print(f"Result: {after}", flush=True)

    print("\n===== FINAL RESULT =====", flush=True)
    print(f"Original triangles: {original}")
    print(f"Final triangles: {total}")
    print(f"Reduction: {(1 - total / original) * 100:.2f}%")

    bpy.ops.export_scene.gltf(
        filepath=str(output),
        export_format="GLB"
    )

    print(f"Output: {output}")
    print(f"Size: {output.stat().st_size / 1048576:.2f} MiB")


if __name__ == "__main__":
    main()
