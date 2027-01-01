import bpy
import math
import random

from pathlib import Path
from mathutils import Vector

ROOT = Path.cwd()

OUTPUT = ROOT / "assets/models/environment/trees/pitangueira"
TEXTURES = ROOT / "assets/models/environment/trees/jacaranda/textures"

OUTPUT.mkdir(parents=True, exist_ok=True)


def create_material(name, filename, foliage=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True

    nodes = mat.node_tree.nodes
    links = mat.node_tree.links

    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.95

    texture = nodes.new("ShaderNodeTexImage")
    texture.image = bpy.data.images.load(
        str(TEXTURES / filename),
        check_existing=True
    )

    links.new(
        texture.outputs["Color"],
        shader.inputs["Base Color"]
    )

    if foliage:
        links.new(
            texture.outputs["Alpha"],
            shader.inputs["Alpha"]
        )

        mat.surface_render_method = 'DITHERED'
        mat.use_backface_culling = False

    return mat


def create_mesh(name, vertices, faces, uvs, mat, smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()

    layer = mesh.uv_layers.new(name="UVMap")

    for polygon, coords in zip(mesh.polygons, uvs):
        polygon.use_smooth = smooth

        for index, uv in zip(polygon.loop_indices, coords):
            layer.data[index].uv = uv

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)

    mesh.materials.append(mat)

    return obj


def generate(lod, sides, card_count):
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)

    rng = random.Random(82731)

    bark = create_material(
        "Pitangueira_Bark",
        "jacaranda_tree_trunk_diff_1k.jpg"
    )

    leaves = create_material(
        "Pitangueira_Leaves",
        str(OUTPUT.parent / "oiti/textures/oiti_leaves_rgba.png"),
        True
    )

    vertices = []
    faces = []
    uvs = []

    def tube(points, radii):
        start = len(vertices)
        points = [Vector(p) for p in points]

        for j, point in enumerate(points):
            tangent = (
                points[min(j + 1, len(points) - 1)]
                - points[max(j - 1, 0)]
            ).normalized()

            reference = Vector((1, 0, 0))

            if abs(tangent.dot(reference)) > 0.9:
                reference = Vector((0, 1, 0))

            axis_x = tangent.cross(reference).normalized()
            axis_y = tangent.cross(axis_x).normalized()

            for i in range(sides):
                angle = math.tau * i / sides

                radius = radii[j] * (
                    1.0 + 0.08 * math.sin(angle * 3)
                )

                vertex = point + radius * (
                    axis_x * math.cos(angle)
                    + axis_y * math.sin(angle)
                )

                vertices.append(tuple(vertex))

        distance = 0.0

        for j in range(len(points) - 1):
            length = (points[j + 1] - points[j]).length

            for i in range(sides):
                k = (i + 1) % sides

                faces.append((
                    start + j * sides + i,
                    start + j * sides + k,
                    start + (j + 1) * sides + k,
                    start + (j + 1) * sides + i
                ))

                uvs.append((
                    (i / sides, distance),
                    ((i + 1) / sides, distance),
                    ((i + 1) / sides, distance + length),
                    (i / sides, distance + length)
                ))

            distance += length

    # Continuous trunk.
    tube(
        [
            (0, 0, 0),
            (0.025, -0.02, 0.35),
            (0.06, 0.03, 0.95),
            (0.02, 0.06, 1.60),
            (0.10, 0.02, 2.25),
            (0.14, 0.03, 3.25)
        ],
        [0.19, 0.15, 0.13, 0.105, 0.075, 0.018]
    )

    clusters = []

    # Main branches.
    for i in range(6):
        angle = i * math.tau / 6 + 0.25

        direction = Vector((
            math.cos(angle),
            math.sin(angle),
            0
        ))

        start = Vector((0.06, 0.03, 1.65 + i * 0.09))

        middle = direction * 0.55
        middle.z = 2.50

        end = direction * 1.15
        end.z = 3.15 + rng.uniform(-0.20, 0.20)

        tube(
            [start, middle, end],
            [0.075, 0.043, 0.012]
        )

        clusters.append(end)

        if lod < 2:
            for side in [-1, 1]:
                a = angle + side * 0.55

                tip = Vector((
                    math.cos(a) * 1.25,
                    math.sin(a) * 1.25,
                    end.z + rng.uniform(0.15, 0.45)
                ))

                tube(
                    [middle, tip],
                    [0.035, 0.009]
                )

                clusters.append(tip)

    # Small surface roots.
    if lod == 0:
        for i in range(5):
            angle = i * math.tau / 5

            tube(
                [
                    (0, 0, 0.20),
                    (
                        math.cos(angle) * 0.22,
                        math.sin(angle) * 0.22,
                        0.09
                    ),
                    (
                        math.cos(angle) * 0.36,
                        math.sin(angle) * 0.36,
                        0.015
                    )
                ],
                [0.085, 0.045, 0.005]
            )

    create_mesh(
        "Pitangueira_Trunk",
        vertices, faces, uvs,
        bark, True
    )

    # Foliage cards combined into a single mesh.
    vertices = []
    faces = []
    uvs = []

    clusters.extend([
        Vector((0, 0, 3.75)),
        Vector((0.35, 0.15, 3.65)),
        Vector((-0.35, -0.15, 3.55))
    ])

    for i in range(card_count):
        center = clusters[i % len(clusters)].copy()

        center += Vector((
            rng.uniform(-0.35, 0.35),
            rng.uniform(-0.35, 0.35),
            rng.uniform(-0.30, 0.30)
        ))

        angle = rng.uniform(0, math.tau)
        tilt = rng.uniform(-0.85, 0.85)

        width = rng.uniform(0.48, 0.82)
        height = rng.uniform(0.45, 0.75)

        if lod == 2:
            width *= 1.25
            height *= 1.25

        right = Vector((
            math.cos(angle),
            math.sin(angle),
            0
        )) * width / 2

        up = Vector((
            -math.sin(angle) * math.sin(tilt),
            math.cos(angle) * math.sin(tilt),
            math.cos(tilt)
        )) * height / 2

        index = len(vertices)

        vertices.extend([
            tuple(center - right - up),
            tuple(center + right - up),
            tuple(center + right + up),
            tuple(center - right + up)
        ])

        faces.append((
            index, index + 1,
            index + 2, index + 3
        ))

        uvs.append((
            (0, 0), (1, 0),
            (1, 1), (0, 1)
        ))

    create_mesh(
        "Pitangueira_Canopy",
        vertices, faces, uvs,
        leaves
    )

    for obj in bpy.context.scene.objects:
        if obj.type == 'MESH':
            for vertex in obj.data.vertices:
                vertex.co.x *= 0.82
                vertex.co.y *= 0.82
                vertex.co.z *= 0.80

    triangles = 0

    for obj in bpy.context.scene.objects:
        if obj.type == 'MESH':
            obj.data.calc_loop_triangles()
            triangles += len(obj.data.loop_triangles)

    destination = OUTPUT / f"lod{lod}.glb"

    bpy.ops.export_scene.gltf(
        filepath=str(destination),
        export_format='GLB',
        export_yup=True
    )

    print(f"[PitangueiraV2] LOD {lod}: {triangles} triangles")
    print(f"[PitangueiraV2] Exported: {destination}")


generate(0, 8, 150)
generate(1, 6, 70)
generate(2, 4, 24)

print("[PitangueiraV2] Generation completed.")
