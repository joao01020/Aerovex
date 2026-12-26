import bpy
import json
import os
import struct
from pathlib import Path

scene = bpy.context.scene

START = 1
END = 721

rig = bpy.data.objects["Human.rig"]
body = bpy.data.objects["Human"]

hair = bpy.data.objects["Human.elvs_daisy_hair"]
cloth = bpy.data.objects["Human.female_elegantsuit01"]

if bpy.context.object and bpy.context.object.mode != "OBJECT":
    bpy.ops.object.mode_set(mode="OBJECT")

scene.frame_start = START
scene.frame_end = END
scene.frame_set(START)

# Validate animation
source = rig.animation_data.action

assert source is not None
assert source.name.startswith("SittingIdle_Final")

hair_keys = hair.data.shape_keys

assert hair_keys is not None
assert hair_keys.key_blocks.get("Hair_Touch_Sway")

hair_action = hair_keys.animation_data.action

assert hair_action is not None

print("[RIG ACTION]", source.name)
print("[HAIR ACTION]", hair_action.name)


def activate(obj):

    bpy.ops.object.select_all(action="DESELECT")

    obj.hide_viewport = False
    obj.hide_set(False)

    obj.select_set(True)

    bpy.context.view_layer.objects.active = obj


# Apply clothing corrections in export memory
activate(cloth)

if cloth.data.shape_keys:

    bpy.ops.object.shape_key_remove(
        all=True,
        apply_mix=True
    )

    print("[CLOTHING] Shape key corrections preserved")


# Apply body masks
activate(body)

masks = [
    modifier.name
    for modifier in body.modifiers
    if modifier.type == "MASK"
]

if masks and body.data.shape_keys:

    bpy.ops.object.shape_key_remove(
        all=True,
        apply_mix=True
    )

for name in masks:

    while body.modifiers.find(name) > 0:

        bpy.ops.object.modifier_move_up(
            modifier=name
        )

    bpy.ops.object.modifier_apply(modifier=name)

    print("[MASK APPLIED]", name)


# Bake visual skeletal animation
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

baked.name = "Camila_Sitting_Baked"

bpy.ops.object.mode_set(mode="OBJECT")

print("[BAKED]", baked.name)
print("[BAKED RANGE]", tuple(baked.frame_range))


# Create synchronized NLA tracks
def setup_track(owner, action):

    animation = owner.animation_data_create()

    for track in list(animation.nla_tracks):
        animation.nla_tracks.remove(track)

    animation.action = None
    animation.use_nla = True

    track = animation.nla_tracks.new()
    track.name = "SittingIdle"

    strip = track.strips.new(
        "SittingIdle",
        START,
        action
    )

    strip.blend_type = "REPLACE"


setup_track(rig, baked)
setup_track(hair_keys, hair_action)

scene.frame_set(START)
bpy.context.view_layer.update()


# Export only Camila
names = [

    "Human",
    "Human.low-poly",
    "Human.tongue01",
    "Human.teeth_shape05",
    "Human.elvs_daisy_hair",
    "Human.female_elegantsuit01",
    "Human.shoes01"
]

bpy.ops.object.select_all(action="DESELECT")

rig.select_set(True)

for name in names:

    obj = bpy.data.objects.get(name)

    if obj is None:
        print("[MISSING OBJECT]", name)
        continue

    obj.hide_viewport = False
    obj.hide_set(False)

    obj.select_set(True)

    print("[EXPORT OBJECT]", name)

bpy.context.view_layer.objects.active = rig

selected = list(bpy.context.selected_objects)

assert rig in selected
assert body in selected
assert hair in selected
assert cloth in selected

assert not any(
    obj.get("bench_reference")
    for obj in selected
)


# Export temporary GLB
output = Path.cwd() / (
    "assets/models/npcs/camila/npc_camila.glb"
)

temporary = output.with_name(
    ".npc_camila.tmp.glb"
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
        export_frame_step=1
    )

    assert "FINISHED" in result

    # Validate GLB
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

    animations = data.get("animations", [])

    assert len(animations) == 1, (
        f"Expected one animation, got {len(animations)}"
    )

    animation = animations[0]

    assert animation["name"] == "SittingIdle"

    channels = animation["channels"]

    paths = {
        channel["target"]["path"]
        for channel in channels
    }

    assert "rotation" in paths
    assert "weights" in paths, "Missing hair animation"

    morph_names = [
        name
        for mesh in data["meshes"]
        for name in mesh.get(
            "extras", {}
        ).get("targetNames", [])
    ]

    assert "Hair_Touch_Sway" in morph_names

    accessors = data["accessors"]

    times = []

    for sampler in animation["samplers"]:

        accessor = accessors[sampler["input"]]

        times.extend(
            accessor.get("min", [])
        )

        times.extend(
            accessor.get("max", [])
        )

    assert times, "Missing animation timestamps"

    duration = max(times) - min(times)

    assert duration >= 29.9, (
        f"Animation too short: {duration}"
    )

    # Replace final asset only after validation
    os.replace(temporary, output)

    print("\n[VALIDATION SUCCESS]")
    print("Animation:", animation["name"])
    print("Duration:", duration)
    print("Channels:", len(channels))
    print("Hair morph:", "Hair_Touch_Sway")
    print("Output:", output)

finally:

    if temporary.exists():
        temporary.unlink()

