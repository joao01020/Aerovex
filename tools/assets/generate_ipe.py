import bpy
import math
import random
import struct
import json

from pathlib import Path
from mathutils import Vector

ROOT = Path.cwd()
OUTPUT = ROOT / "assets/models/environment/trees/ipe_amarelo"

# Reuse only the existing mesh and material helpers.
helper = (ROOT / "tools/assets/generate_oiti.py").read_text()
exec(helper.split("def generate(")[0])

OUTPUT = ROOT / "assets/models/environment/trees/ipe_amarelo"

def generate(lod, sides, card_count):
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)

    rng = random.Random(9317)

    bark = create_material(
        "Ipe_Bark",
        "jacaranda_tree_trunk_diff_1k.jpg"
    )

    flowers = create_material(
        "Ipe_Flowers",
        str(OUTPUT / "textures/flowers_rgba.png"),
        True
    )

    vertices = []
    faces = []
    uvs = []

    def tube(points, radii):
        points = [Vector(p) for p in points]
        start = len(vertices)

        for j, point in enumerate(points):
            tangent = (
                points[min(j+1, len(points)-1)]
                - points[max(j-1, 0)]
            ).normalized()

            ref = Vector((1, 0, 0))

            if abs(tangent.dot(ref)) > 0.9:
                ref = Vector((0, 1, 0))

            axis_x = tangent.cross(ref).normalized()
            axis_y = tangent.cross(axis_x).normalized()

            for i in range(sides):
                a = math.tau * i / sides

                v = point + radii[j] * (
                    axis_x * math.cos(a)
                    + axis_y * math.sin(a)
                )

                vertices.append(tuple(v))

        for j in range(len(points)-1):
            for i in range(sides):
                k = (i+1) % sides

                faces.append((
                    start+j*sides+i,
                    start+j*sides+k,
                    start+(j+1)*sides+k,
                    start+(j+1)*sides+i
                ))

                uvs.append((
                    (i/sides, j),
                    ((i+1)/sides, j),
                    ((i+1)/sides, j+1),
                    (i/sides, j+1)
                ))

    tube(
        [
            (0, 0, 0),
            (0.04, 0.02, 0.8),
            (-0.06, 0.05, 1.7),
            (0.12, 0.02, 2.6),
            (0.18, 0.08, 3.8)
        ],
        [0.17, 0.135, 0.10, 0.065, 0.012]
    )

    clusters = []

    for i in range(5):
        a = i * math.tau / 5 + 0.4

        start = Vector((0.05, 0.03, 2.0+i*0.12))

        middle = Vector((
            math.cos(a)*0.65,
            math.sin(a)*0.65,
            3.1
        ))

        end = Vector((
            math.cos(a)*1.4,
            math.sin(a)*1.4,
            4.0 + math.sin(i*1.7)*0.35
        ))

        tube(
            [start, middle, end],
            [0.065, 0.038, 0.012]
        )

        clusters.append(end)

        for side in [-1, 1]:
            angle = a + side*0.48

            tip = Vector((
                math.cos(angle)*1.35,
                math.sin(angle)*1.35,
                end.z + 0.35
            ))

            if lod < 2:
                tube([middle, tip], [0.026, 0.007])

            clusters.append(tip)

    clusters.append(Vector((0.18, 0.08, 4.5)))

    create_mesh(
        "Ipe_Trunk",
        vertices, faces, uvs,
        bark, True
    )

    vertices = []
    faces = []
    uvs = []

    for i in range(card_count):
        center = clusters[i % len(clusters)].copy()

        center += Vector((
            rng.uniform(-0.30, 0.30),
            rng.uniform(-0.30, 0.30),
            rng.uniform(-0.25, 0.25)
        ))

        a = rng.uniform(0, math.tau)
        tilt = rng.uniform(-0.9, 0.9)
        size = rng.uniform(0.45, 0.80)

        if lod == 2:
            size *= 1.35

        right = Vector((
            math.cos(a),
            math.sin(a),
            0
        )) * size/2

        up = Vector((
            -math.sin(a)*math.sin(tilt),
            math.cos(a)*math.sin(tilt),
            math.cos(tilt)
        )) * size/2

        n = len(vertices)

        vertices.extend([
            tuple(center-right-up),
            tuple(center+right-up),
            tuple(center+right+up),
            tuple(center-right+up)
        ])

        faces.append((n, n+1, n+2, n+3))

        uvs.append((
            (0, 0), (1, 0),
            (1, 1), (0, 1)
        ))

    create_mesh(
        "Ipe_Flowers",
        vertices, faces, uvs,
        flowers
    )

    destination = OUTPUT / f"lod{lod}.glb"

    bpy.ops.export_scene.gltf(
        filepath=str(destination),
        export_format='GLB',
        export_yup=True
    )

    # Force alpha masking in the exported GLB.
    data = destination.read_bytes()
    offset = 12
    chunks = []

    while offset < len(data):
        length, kind = struct.unpack_from("<II", data, offset)
        offset += 8

        content = data[offset:offset+length]
        offset += length

        if kind == 0x4E4F534A:
            model = json.loads(content)

            for mat in model.get("materials", []):
                if "Ipe_Flowers" in mat.get("name", ""):
                    mat["alphaMode"] = "MASK"
                    mat["alphaCutoff"] = 0.45
                    mat["doubleSided"] = True

            content = json.dumps(model).encode("utf-8")
            content += b" " * ((-len(content)) % 4)

        chunks.append(
            struct.pack("<II", len(content), kind)
            + content
        )

    body = b"".join(chunks)

    destination.write_bytes(
        struct.pack("<4sII", b"glTF", 2, len(body)+12)
        + body
    )

    triangles = 0

    for obj in bpy.context.scene.objects:
        if obj.type == 'MESH':
            obj.data.calc_loop_triangles()
            triangles += len(obj.data.loop_triangles)

    print(f"[Ipe] LOD {lod}: {triangles} triangles")


generate(0, 8, 180)
generate(1, 5, 64)
generate(2, 3, 24)

print("[Ipe] Generation completed.")
