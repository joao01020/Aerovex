import bpy
import json
import struct
import copy

from pathlib import Path

# ==================================================
# CONFIGURATION
# ==================================================

START = 1
END = 721
FPS = 24

OUTPUT = Path.cwd() / (
    "assets/models/npcs/marcos/npc_marcos.glb"
)

TEMP = OUTPUT.with_name(".npc_marcos_export.glb")

OUTPUT.parent.mkdir(
    parents=True,
    exist_ok=True
)

scene = bpy.context.scene

rig = bpy.data.objects.get("Human.rig")

assert rig is not None
assert rig.animation_data
assert rig.animation_data.action

scene.frame_start = START
scene.frame_end = END
scene.render.fps = FPS
scene.render.fps_base = 1

scene.frame_set(START)

bpy.context.view_layer.update()

print("[RIG ACTION]", rig.animation_data.action.name)

# ==================================================
# COLLECT EXPORT OBJECTS
# ==================================================

objects = []

for obj in rig.children_recursive:

    if obj.type != "MESH":
        continue

    if obj.hide_get():
        continue

    if any(
        token in obj.name.lower()
        for token in [
            "low-poly",
            "bone_shape"
        ]
    ):
        continue

    objects.append(obj)

for name in [
    "Sleeping_Blanket",
    "Sleeping_Cardboard",
    "Sleeping_BeverageBottle"
]:

    obj = bpy.data.objects.get(name)

    assert obj is not None, f"Missing object: {name}"

    if obj not in objects:

        objects.append(obj)

# ==================================================
# NLA TRACK HELPER
# ==================================================

def configure_nla(owner, action):

    data = owner.animation_data_create()

    data.action = None

    for track in list(data.nla_tracks):

        data.nla_tracks.remove(track)

    track = data.nla_tracks.new()

    track.name = "SleepingIdle"

    strip = track.strips.new(
        "SleepingIdle",
        START,
        action
    )

    strip.extrapolation = "NOTHING"

    return track

# ==================================================
# MESH SNAPSHOT HELPER
# ==================================================

def snapshot(obj):

    bpy.context.view_layer.update()

    depsgraph = (
        bpy.context.evaluated_depsgraph_get()
    )

    evaluated = obj.evaluated_get(depsgraph)

    return bpy.data.meshes.new_from_object(
        evaluated,
        preserve_all_data_layers=True,
        depsgraph=depsgraph
    )

# ==================================================
# APPLY STATIC MORPHS AND MASKS
# ==================================================

animated_meshes = []

for obj in objects:

    print("[PROCESSING]", obj.name)

    keys = obj.data.shape_keys

    target = None
    samples = None

    if keys:

        for name in [
            "Marcos_Breathing",
            "Blanket_Breathing"
        ]:

            candidate = keys.key_blocks.get(name)

            if candidate is None:
                continue

            data = keys.animation_data

            if not data or not data.action:
                continue

            curve = data.action.fcurves.find(
                candidate.path_from_id("value")
            )

            if curve is None:
                continue

            target = candidate

            samples = [
                (frame, curve.evaluate(frame))
                for frame in range(
                    START,
                    END + 1,
                    2
                )
            ]

            break

    target_name = target.name if target else None

    # Save static shape values.

    if keys:

        values = {
            key.name: key.value
            for key in keys.key_blocks
            if key != keys.reference_key
        }

        keys.animation_data_clear()

        for name, value in values.items():

            keys.key_blocks[name].value = value

        if target:

            target.value = 0.0

    # Temporarily disable skeletal deformation.
    # Keep body masks and blanket thickness enabled.

    armatures = [
        modifier
        for modifier in obj.modifiers
        if modifier.type == "ARMATURE"
    ]

    states = [
        (modifier, modifier.show_viewport)
        for modifier in armatures
    ]

    for modifier in armatures:

        modifier.show_viewport = False

    # Remove hidden MakeHuman geometry.

    for modifier in obj.modifiers:

        if modifier.type == "MASK":

            name = modifier.name.lower()

            if (
                "hide helpers" in name
                or name.startswith("delete")
            ):

                modifier.show_viewport = True

    base_mesh = snapshot(obj)

    full_mesh = None

    if target:

        target.value = 1.0

        full_mesh = snapshot(obj)

        assert (
            len(base_mesh.vertices)
            == len(full_mesh.vertices)
        ), f"Morph topology mismatch: {obj.name}"

        assert (
            len(base_mesh.polygons)
            == len(full_mesh.polygons)
        ), f"Morph face mismatch: {obj.name}"

        assert all(
            tuple(a.vertices) == tuple(b.vertices)
            for a, b in zip(
                base_mesh.polygons,
                full_mesh.polygons
            )
        ), f"Morph topology order mismatch: {obj.name}"

    # Non-armature modifiers are now baked into the mesh.

    for modifier in list(obj.modifiers):

        if modifier.type != "ARMATURE":

            obj.modifiers.remove(modifier)

    obj.data = base_mesh

    # Verify skin weights survived mesh conversion.

    if armatures and len(obj.vertex_groups):

        assert any(
            vertex.groups
            for vertex in obj.data.vertices
        ), f"Skin weights lost: {obj.name}"

    # Recover only the animated breathing morph.

    if full_mesh is not None:

        obj.shape_key_add(name="Basis")

        key = obj.shape_key_add(
            name=target_name
        )

        for index, vertex in enumerate(
            full_mesh.vertices
        ):

            key.data[index].co = vertex.co

        bpy.data.meshes.remove(full_mesh)

        for frame, value in samples:

            key.value = max(
                0.0,
                min(1.0, value)
            )

            key.keyframe_insert(
                data_path="value",
                frame=frame
            )

        keys = obj.data.shape_keys

        morph_action = keys.animation_data.action

        morph_action.name = (
            "Marcos_Morph_" + obj.name
        )

        morph_action.use_fake_user = True

        for curve in morph_action.fcurves:

            for point in curve.keyframe_points:

                point.interpolation = "LINEAR"

        configure_nla(
            keys,
            morph_action
        )

        animated_meshes.append(obj.name)

        print("[MORPH PRESERVED]", target_name)

    for modifier, state in states:

        modifier.show_viewport = state

assert "Sleeping_Blanket" in animated_meshes, (
    "Blanket breathing animation not found"
)

# ==================================================
# BAKE SKELETON ANIMATION
# ==================================================

bpy.ops.object.select_all(action="DESELECT")

rig.hide_set(False)
rig.hide_viewport = False

rig.select_set(True)

bpy.context.view_layer.objects.active = rig

scene.frame_set(START)

bpy.context.view_layer.update()

bpy.ops.nla.bake(
    frame_start=START,
    frame_end=END,
    step=2,
    only_selected=False,
    visual_keying=True,
    clear_constraints=True,
    clear_parents=False,
    use_current_action=False,
    clean_curves=False,
    bake_types={"POSE"}
)

baked = rig.animation_data.action

assert baked is not None

baked.name = "Marcos_Sleeping_Baked"
baked.use_fake_user = True

configure_nla(
    rig,
    baked
)

print("[BAKED]", baked.name)

# ==================================================
# SELECT FINAL EXPORT OBJECTS
# ==================================================

bpy.ops.object.select_all(action="DESELECT")

for obj in [rig] + objects:

    obj.hide_set(False)
    obj.hide_viewport = False

    obj.select_set(True)

    print("[EXPORT OBJECT]", obj.name)

scene.frame_set(START)

bpy.context.view_layer.update()

# ==================================================
# EXPORT GLB
# ==================================================

try:

    bpy.ops.export_scene.gltf(
        filepath=str(TEMP),
        export_format="GLB",
        use_selection=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_frame_step=2,
        export_optimize_animation_size=True,
        export_morph=True,
        export_morph_animation=True,
        export_morph_normal=True,
        export_skins=True,
        export_leaf_bone=False,
        export_apply=False,
        export_draco_mesh_compression_enable=False
    )

    # ==================================================
    # READ GLB CHUNKS
    # ==================================================

    data = TEMP.read_bytes()

    magic, version, total = struct.unpack_from(
        "<4sII", data, 0
    )

    assert magic == b"glTF"
    assert version == 2

    chunks = []
    offset = 12

    while offset < len(data):

        size, kind = struct.unpack_from(
            "<II", data, offset
        )

        offset += 8

        payload = data[offset:offset + size]

        chunks.append((kind, payload))

        offset += size

    document = json.loads(chunks[0][1])

    # ==================================================
    # HAIR ALPHA FIX
    # ==================================================

    materials = document.get("materials", [])
    meshes = document.get("meshes", [])

    fixed = {}

    for node in document.get("nodes", []):

        if "mesh" not in node:
            continue

        mesh = meshes[node["mesh"]]

        name = (
            node.get("name", "")
            + mesh.get("name", "")
        ).lower()

        if not any(
            token in name
            for token in [
                "hair",
                "eyebrow",
                "eyelash",
                "short04"
            ]
        ):
            continue

        for primitive in mesh["primitives"]:

            if "material" not in primitive:
                continue

            index = primitive["material"]

            if index not in fixed:

                mat = copy.deepcopy(
                    materials[index]
                )

                mat["name"] = (
                    mat.get("name", "Hair")
                    + "__MarcosFix"
                )

                mat["doubleSided"] = True

                if mat.get("alphaMode") in [
                    "BLEND",
                    "MASK"
                ]:

                    mat["alphaMode"] = "MASK"
                    mat["alphaCutoff"] = 0.15

                fixed[index] = len(materials)

                materials.append(mat)

            primitive["material"] = fixed[index]

    # ==================================================
    # VALIDATE ANIMATION
    # ==================================================

    animations = document.get("animations", [])

    assert len(animations) == 1, (
        f"Expected one animation, found {len(animations)}"
    )

    animation = animations[0]

    assert animation["name"] == "SleepingIdle"

    nodes = document["nodes"]

    morph_targets = [
        nodes[channel["target"]["node"]].get(
            "name", ""
        )
        for channel in animation["channels"]
        if channel["target"]["path"] == "weights"
    ]

    assert any(
        "blanket" in name.lower()
        for name in morph_targets
    ), "Blanket morph channel missing"

    assert any(
        channel["target"]["path"] == "rotation"
        for channel in animation["channels"]
    ), "Skeleton rotation channels missing"

    accessors = document["accessors"]

    durations = []

    for sampler in animation["samplers"]:

        accessor = accessors[sampler["input"]]

        if "min" in accessor and "max" in accessor:

            durations.append(
                accessor["max"][0]
                - accessor["min"][0]
            )

    duration = max(durations)

    assert abs(duration - 30.0) < 0.1, (
        f"Unexpected duration: {duration}"
    )

    # ==================================================
    # WRITE VALIDATED GLB
    # ==================================================

    payload = json.dumps(
        document,
        separators=(",", ":")
    ).encode("utf-8")

    payload += b" " * (
        (-len(payload)) % 4
    )

    chunks[0] = (
        chunks[0][0],
        payload
    )

    binary = b"".join(
        struct.pack("<II", len(chunk), kind)
        + chunk
        for kind, chunk in chunks
    )

    TEMP.write_bytes(
        struct.pack(
            "<4sII",
            b"glTF",
            2,
            12 + len(binary)
        )
        + binary
    )

    TEMP.replace(OUTPUT)

    print("\n[VALIDATION SUCCESS]")
    print("Animation:", animation["name"])
    print("Duration:", duration)
    print("Channels:", len(animation["channels"]))
    print("Morph targets:", morph_targets)
    print("Hair materials corrected:", len(fixed))
    print("Output:", OUTPUT)

finally:

    if TEMP.exists():

        TEMP.unlink()
