import bpy
import json
import os
import struct

from pathlib import Path

scene = bpy.context.scene

rig = bpy.data.objects["Human.rig"]
guitar = bpy.data.objects["Daniel_Guitar"]

if bpy.context.object:
    if bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")

source = rig.animation_data.action

assert source is not None, "Missing animation"

assert source.name.startswith(
    ("Daniel_", "GuitarPlayingIdle")
), f"Unexpected animation: {source.name}"

START = int(source.frame_range[0])
END = int(source.frame_range[1])

scene.use_preview_range = False
scene.frame_start = START
scene.frame_end = END
scene.frame_set(START)

fps = scene.render.fps / scene.render.fps_base

expected_duration = (END - START) / fps

print("[SOURCE ACTION]", source.name)
print("[FRAME RANGE]", START, END)
print("[EXPECTED DURATION]", expected_duration)


def activate(obj):

    bpy.ops.object.select_all(action="DESELECT")

    obj.hide_viewport = False
    obj.hide_set(False)

    obj.select_set(True)

    bpy.context.view_layer.objects.active = obj


def belongs_to_rig(obj):

    for modifier in obj.modifiers:

        if modifier.type == "ARMATURE":
            if modifier.object == rig:
                return True

    parent = obj.parent

    while parent is not None:

        if parent == rig:
            return True

        parent = parent.parent

    return False


# Select only visible character meshes.

meshes = []

for obj in scene.objects:

    if obj.type != "MESH":
        continue

    if obj == guitar:
        continue

    if not belongs_to_rig(obj):
        continue

    if not obj.visible_get():
        continue

    if obj.hide_render:
        continue

    meshes.append(obj)

    print("[CHARACTER MESH]", obj.name)

assert meshes, "Missing character meshes"

assert any(
    obj.name == "Human"
    or obj.name.startswith("Human.low-poly")
    for obj in meshes
), "Missing body mesh"

assert any(
    "casualsuit" in obj.name.lower()
    for obj in meshes
), "Missing Daniel clothing"


# Preserve clothing shape corrections.

for obj in meshes:

    name = obj.name.lower()

    if (
        "casualsuit" in name
        or "shoes" in name
    ):

        activate(obj)

        if obj.data.shape_keys:

            bpy.ops.object.shape_key_remove(
                all=True,
                apply_mix=True
            )

            print("[CLOTHING FIXED]", obj.name)


# Apply body masks.

for obj in meshes:

    masks = [
        modifier.name
        for modifier in obj.modifiers
        if modifier.type == "MASK"
    ]

    if not masks:
        continue

    activate(obj)

    if obj.data.shape_keys:

        bpy.ops.object.shape_key_remove(
            all=True,
            apply_mix=True
        )

    for name in masks:

        while obj.modifiers.find(name) > 0:

            bpy.ops.object.modifier_move_up(
                modifier=name
            )

        bpy.ops.object.modifier_apply(
            modifier=name
        )

        print("[MASK APPLIED]", obj.name, name)


# Bake final skeletal animation.

activate(rig)

bpy.ops.object.mode_set(mode="POSE")

result = bpy.ops.nla.bake(
    frame_start=START,
    frame_end=END,
    step=1,

    only_selected=False,
    visual_keying=True,

    clear_constraints=True,
    clear_parents=False,

    use_current_action=False,
    clean_curves=False,

    bake_types={"POSE"}
)

assert "FINISHED" in result

baked = rig.animation_data.action

assert baked is not None

baked.name = "Daniel_Guitar_Baked"

bpy.ops.object.mode_set(mode="OBJECT")

print("[BAKED]", baked.name)


# Export a single NLA animation.

animation = rig.animation_data_create()

for track in list(animation.nla_tracks):
    animation.nla_tracks.remove(track)

animation.action = None
animation.use_nla = True

track = animation.nla_tracks.new()

track.name = "GuitarPlayingIdle"

strip = track.strips.new(
    "GuitarPlayingIdle",
    START,
    baked
)

strip.blend_type = "REPLACE"

scene.frame_set(START)

bpy.context.view_layer.update()


# Select character and guitar only.

bpy.ops.object.select_all(action="DESELECT")

rig.select_set(True)

for obj in meshes + [guitar]:

    obj.hide_viewport = False
    obj.hide_set(False)
    obj.select_set(True)

    print("[EXPORT OBJECT]", obj.name)

bpy.context.view_layer.objects.active = rig

selected = list(bpy.context.selected_objects)

assert rig in selected
assert guitar in selected

assert not any(
    obj.name.startswith("Daniel_Seat_Reference")
    for obj in selected
)


# Export temporary GLB.

output = Path.cwd() / (
    "assets/models/npcs/daniel/npc_daniel.glb"
)

output.parent.mkdir(
    parents=True,
    exist_ok=True
)

temporary = output.with_name(
    ".npc_daniel.tmp.glb"
)

try:

    result = bpy.ops.export_scene.gltf(
        filepath=str(temporary),

        export_format="GLB",
        use_selection=True,

        export_cameras=False,
        export_lights=False,

        export_apply=False,

        export_skins=True,
        export_morph=True,

        export_animations=True,
        export_animation_mode="NLA_TRACKS",

        export_force_sampling=True,
        export_frame_range=True,
        export_frame_step=2,

        export_draco_mesh_compression_enable=False
    )

    assert "FINISHED" in result

    # Validate GLB.

    with temporary.open("rb") as file:

        assert file.read(4) == b"glTF"

        file.read(8)

        size, _ = struct.unpack(
            "<II",
            file.read(8)
        )

        data = json.loads(file.read(size))

    assert data.get("meshes"), "Missing meshes"

    assert data.get("skins"), "Missing skeleton"

    assert any(
        "Daniel_Guitar" in node.get("name", "")
        for node in data.get("nodes", [])
    ), "Missing guitar"

    animations = data.get("animations", [])

    assert len(animations) == 1, (
        f"Expected one animation, got {len(animations)}"
    )

    animation = animations[0]

    assert animation["name"] == "GuitarPlayingIdle"

    channels = animation["channels"]

    paths = {
        channel["target"]["path"]
        for channel in channels
    }

    assert "rotation" in paths

    accessors = data["accessors"]

    times = []

    for sampler in animation["samplers"]:

        accessor = accessors[sampler["input"]]

        times.extend(accessor.get("min", []))
        times.extend(accessor.get("max", []))

    assert times

    duration = max(times) - min(times)

    assert abs(duration - expected_duration) < 0.15

    # Replace asset only after validation.

    os.replace(temporary, output)

    print("\n[VALIDATION SUCCESS]")
    print("Animation:", animation["name"])
    print("Duration:", duration)
    print("Channels:", len(channels))
    print("Guitar: Included")
    print("Meshes:", len(data["meshes"]))
    print("File size:", output.stat().st_size)
    print("Output:", output)

finally:

    if temporary.exists():
        temporary.unlink()

