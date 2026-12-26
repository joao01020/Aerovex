import bpy
import json
import struct
import os
from pathlib import Path

scene = bpy.context.scene

if bpy.context.object and bpy.context.object.mode != "OBJECT":
    bpy.ops.object.mode_set(mode="OBJECT")

scene.frame_set(1)

rig = bpy.data.objects["Human.rig"]
body = bpy.data.objects["Human"]
cigarette = bpy.data.objects["Cigarette"]

assert rig.type == "ARMATURE"
assert cigarette.parent == rig

rig.hide_set(False)
rig.hide_viewport = False

bpy.ops.object.select_all(action="DESELECT")

body.hide_set(False)
body.select_set(True)
bpy.context.view_layer.objects.active = body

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
        bpy.ops.object.modifier_move_up(modifier=name)

    bpy.ops.object.modifier_apply(modifier=name)

    print("[MASK APPLIED]", name)

bpy.ops.object.select_all(action="DESELECT")

rig.select_set(True)
bpy.context.view_layer.objects.active = rig

for obj in rig.children_recursive:
    if obj.type != "MESH":
        continue

    if "bone_shape" in obj.name.lower():
        continue

    obj.hide_viewport = False
    obj.hide_set(False)
    obj.select_set(True)

cigarette.data.shape_keys.key_blocks["Burned"].value = 0.0

selected = list(bpy.context.selected_objects)

assert rig in selected
assert body in selected
assert cigarette in selected

for obj in selected:
    print("[EXPORT OBJECT]", obj.name)

output = Path.cwd() / (
    "assets/models/npcs/augusto/npc_augusto.glb"
)

temporary = output.with_name(".npc_augusto.tmp.glb")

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
        export_animation_mode="ACTIVE_ACTIONS",
        export_nla_strips_merged_animation_name="SmokingIdle",
        export_force_sampling=True,
        export_frame_range=True,
        export_frame_step=1
    )

    assert "FINISHED" in result

    with temporary.open("rb") as file:
        assert file.read(4) == b"glTF"
        file.read(8)
        size, _ = struct.unpack("<II", file.read(8))
        data = json.loads(file.read(size))

    assert data.get("meshes"), "Missing meshes"
    assert data.get("skins"), "Missing skeleton"
    assert data.get("animations"), "Missing animations"

    shape_keys = [
        name
        for mesh in data.get("meshes", [])
        for name in mesh.get("extras", {}).get(
            "targetNames", []
        )
    ]

    assert "Burned" in shape_keys, "Missing Burned shape key"

    os.replace(temporary, output)

    print("\n[SUCCESS] NPC exported:", output)

finally:
    if temporary.exists():
        temporary.unlink()
