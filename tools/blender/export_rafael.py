import bpy
import json
import struct
import os
from pathlib import Path

scene = bpy.context.scene

if bpy.context.object and bpy.context.object.mode != "OBJECT":
    bpy.ops.object.mode_set(mode="OBJECT")

scene.frame_start = 1
scene.frame_end = 481
scene.render.use_simplify = False
scene.frame_set(1)

rig = bpy.data.objects["Human.rig"]
body = bpy.data.objects["Human"]
phone = bpy.data.objects["Smartphone"]

assert rig.type == "ARMATURE"
assert phone.parent == rig
assert phone.parent_type == "BONE"
assert phone.parent_bone

assert rig.animation_data
assert rig.animation_data.action

rig.animation_data.action.name = "PhoneVoiceMessage"

print("[PHONE BONE]", phone.parent_bone)
print("[ACTIVE ACTION]", rig.animation_data.action.name)

rig.hide_set(False)
rig.hide_viewport = False

# Bake the evaluated IK animation into independent bone transforms.
source_action = rig.animation_data.action
source_action.name = "PhoneVoiceMessage_Source"

bpy.ops.object.select_all(action="DESELECT")

rig.select_set(True)
bpy.context.view_layer.objects.active = rig

bpy.ops.object.mode_set(mode="POSE")

result = bpy.ops.nla.bake(
    frame_start=1,
    frame_end=481,
    step=1,
    only_selected=False,
    visual_keying=True,
    clear_constraints=True,
    clear_parents=False,
    use_current_action=False,
    clean_curves=False,
    bake_types={"POSE"}
)

assert "FINISHED" in result, "Animation baking failed"

bpy.ops.object.mode_set(mode="OBJECT")

baked_action = rig.animation_data.action

assert baked_action is not None

baked_action.name = "PhoneVoiceMessage"

# Remove backup actions only from this temporary export session.
for other_action in list(bpy.data.actions):
    if other_action != baked_action:
        bpy.data.actions.remove(other_action, do_unlink=True)

# Verify that the baked bones still move.
scene.frame_set(1)
bpy.context.view_layer.update()

reference = {
    bone.name: bone.matrix.copy()
    for bone in rig.pose.bones
}

scene.frame_set(300)
bpy.context.view_layer.update()

changed = sum(
    any(
        abs(
            bone.matrix[row][col]
            - reference[bone.name][row][col]
        ) > 0.00001
        for row in range(4)
        for col in range(4)
    )
    for bone in rig.pose.bones
)

assert changed > 0, "Baked animation contains no movement"

scene.frame_set(1)
bpy.context.view_layer.update()

print("[BAKE SUCCESS] Frames: 481")
print("[BAKE SUCCESS] Moving bones:", changed)
print("[BAKE SUCCESS] Action:", baked_action.name)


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

print("[PHONE POLYGONS]", len(phone.data.polygons))

selected = list(bpy.context.selected_objects)

assert rig in selected
assert body in selected
assert phone in selected

for obj in selected:
    print("[EXPORT OBJECT]", obj.name)

output = Path.cwd() / (
    "assets/models/npcs/rafael/npc_rafael.glb"
)

output.parent.mkdir(parents=True, exist_ok=True)
temporary = output.with_name(".npc_rafael.tmp.glb")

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
        export_animation_mode="ACTIONS",
        export_nla_strips_merged_animation_name="PhoneVoiceMessage",
        export_force_sampling=False,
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

    node_names = [
        node.get("name", "")
        for node in data.get("nodes", [])
    ]

    assert "Smartphone" in node_names, "Missing smartphone"

    animation_names = [
        animation.get("name", "")
        for animation in data["animations"]
    ]

    print("[ANIMATIONS]", animation_names)

    assert len(animation_names) == 1, "Unexpected animation count"

    os.replace(temporary, output)

    print("\n[SUCCESS] NPC exported:", output)

finally:
    if temporary.exists():
        temporary.unlink()
