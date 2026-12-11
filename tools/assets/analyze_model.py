import argparse
import sys
from pathlib import Path

import bpy


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])

    source = Path(args.input).expanduser().resolve()

    if not source.is_file():
        raise FileNotFoundError(source)

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

    bpy.ops.import_scene.gltf(filepath=str(source))

    total_vertices = 0
    total_triangles = 0

    print("\n===== MODEL ANALYSIS =====")

    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue

        mesh = obj.data
        mesh.calc_loop_triangles()

        vertices = len(mesh.vertices)
        triangles = len(mesh.loop_triangles)

        total_vertices += vertices
        total_triangles += triangles

        print(f"\nObject: {obj.name}")
        print(f"Vertices: {vertices}")
        print(f"Triangles: {triangles}")
        print(f"Dimensions: {tuple(round(v, 2) for v in obj.dimensions)}")
        print(f"Materials: {[m.name for m in mesh.materials if m]}")

    if total_triangles == 0:
        raise RuntimeError("No mesh geometry found")

    print("\n===== TOTAL =====")
    print(f"Vertices: {total_vertices}")
    print(f"Triangles: {total_triangles}")


if __name__ == "__main__":
    main()
