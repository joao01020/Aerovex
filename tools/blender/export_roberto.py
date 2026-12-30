import bpy
import sys
from pathlib import Path

args = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
if len(args) != 1:
    raise RuntimeError("Pass the output GLB path after --.")
output = Path(args[0]).resolve()
rig = bpy.data.objects.get("Human.rig")
if not rig or rig.type != 'ARMATURE':
    raise RuntimeError("Human.rig not found.")
ad = rig.animation_data
if not ad or not ad.action or not ad.action.name.startswith("SecurityIdleRadioVoice"):
    raise RuntimeError("Save the blend with SecurityIdleRadioVoice active.")
if any(not t.mute and t.strips for t in ad.nla_tracks):
    raise RuntimeError("Active NLA strips found.")
scene = bpy.context.scene
first, last = map(round, ad.action.frame_range)
fps = scene.render.fps / scene.render.fps_base
if abs((last-first)/fps-40.0) > 0.15:
    raise RuntimeError("Expected a 40 second action.")
# Background process only: never save modifications back to the source blend.
if bpy.context.object and bpy.context.object.mode != 'OBJECT':
    bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.object.select_all(action='DESELECT')
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='POSE')
# Bake all 160+ pose bones, including IK evaluation and jaw keys.
bpy.ops.nla.bake(frame_start=first, frame_end=last, step=1,
    only_selected=False, visual_keying=True, clear_constraints=True,
    use_current_action=False, clean_curves=False, bake_types={'POSE'})
if not rig.animation_data.action:
    raise RuntimeError("Bake failed.")
baked = rig.animation_data.action
baked.name = "SecurityIdleRadioVoiceBaked"
# The background process may have stashed past actions. Exclude all backups.
for track in list(rig.animation_data.nla_tracks):
    rig.animation_data.nla_tracks.remove(track)
for action in list(bpy.data.actions):
    if action != baked:
        bpy.data.actions.remove(action)

bpy.ops.object.mode_set(mode='OBJECT')
# Normalize time to zero explicitly. glTF in Blender 4.3 can
# retain a one-frame offset even with export_anim_slide_to_zero.
for curve in baked.fcurves:
    for key in curve.keyframe_points:
        key.co.x -= first
        key.handle_left.x -= first
        key.handle_right.x -= first
    curve.update()
baked.use_frame_range = False
scene.frame_start, scene.frame_end = 0,last-first
scene.frame_set(0)
bpy.context.view_layer.update()
# Include original character geometry and bone-parented accessories, not camera.
def belongs(obj):
    p=obj
    while p:
        if p == rig:
            return True
        p=p.parent
    return any(m.type=='ARMATURE' and m.object==rig for m in obj.modifiers)
bpy.ops.object.select_all(action='DESELECT')
rig.select_set(True)
selected=[]

# FILTER DUPLICATE BODY

body_candidates = [
    bpy.data.objects.get("Human"),
    bpy.data.objects.get("Human.low-poly")
]

hidden_bodies = []

for body in body_candidates:

    if body is None:
        continue

    hidden = (
        body.hide_get()
        or body.hide_viewport
        or body.hide_render
        or not body.visible_get()
    )

    print(
        "[BODY]",
        body.name,
        "Hidden:", hidden,
        "Vertices:", len(body.data.vertices)
    )

    if hidden:
        hidden_bodies.append(body.name)

main_body = bpy.data.objects.get("Human")
proxy_body = bpy.data.objects.get("Human.low-poly")

if main_body is None or proxy_body is None:
    raise RuntimeError("Expected body meshes not found.")

if len(main_body.data.vertices) != 19158:
    raise RuntimeError("Main body geometry changed.")

if len(proxy_body.data.vertices) != 96:
    raise RuntimeError("Proxy geometry changed.")

excluded_body = proxy_body.name

# RESTORE EYE GEOMETRY

def mesh_bounds(obj):

    points = [
        obj.matrix_world @ vertex.co
        for vertex in obj.data.vertices
    ]

    minimum = [
        min(p[i] for p in points)
        for i in range(3)
    ]

    maximum = [
        max(p[i] for p in points)
        for i in range(3)
    ]

    return minimum, maximum


body_min, body_max = mesh_bounds(main_body)

eye_min, eye_max = mesh_bounds(proxy_body)

body_height = body_max[2] - body_min[2]

eye_size = [
    eye_max[i] - eye_min[i]
    for i in range(3)
]

eye_center_z = (
    eye_min[2] + eye_max[2]
) / 2.0

relative_height = (
    eye_center_z - body_min[2]
) / body_height

print("=== EYE DIAGNOSTIC ===")
print("Eye vertices:", len(proxy_body.data.vertices))
print("Eye dimensions:", eye_size)
print("Relative height:", relative_height)

print("Eye materials:", [
    m.name for m in proxy_body.data.materials
    if m is not None
])

if (
    max(eye_size) < body_height * 0.25
    and relative_height > 0.75
):

    excluded_body = None

    print("[OK] Eye geometry identified.")
    print("[OK] Original eyes restored.")

else:

    raise RuntimeError(
        "Cannot confirm eye geometry. Inspect diagnostic."
    )

# BAKE HUMAN MASKS

body = main_body

print("=== HUMAN MODIFIERS ===")

for modifier in body.modifiers:
    print(
        modifier.name,
        modifier.type,
        modifier.show_viewport
    )

masks = [
    m for m in body.modifiers
    if m.type == 'MASK' and m.show_viewport
]

if not masks:
    raise RuntimeError(
        "No active body masks found. Inspect modifiers."
    )

original_count = len(body.data.vertices)

states = {
    m.name: m.show_viewport
    for m in body.modifiers
}

mask_names = [m.name for m in masks]

# Evaluate only masks, without baking the armature.

for modifier in body.modifiers:
    modifier.show_viewport = modifier.name in mask_names

bpy.context.view_layer.update()

depsgraph = bpy.context.evaluated_depsgraph_get()

evaluated_body = body.evaluated_get(depsgraph)

clean_mesh = bpy.data.meshes.new_from_object(
    evaluated_body,
    preserve_all_data_layers=True,
    depsgraph=depsgraph
)

clean_count = len(clean_mesh.vertices)

print("Original vertices:", original_count)
print("Clean vertices:", clean_count)

if clean_count >= original_count or clean_count < 1000:
    raise RuntimeError("Unexpected mask result.")

weighted = sum(
    1 for vertex in clean_mesh.vertices
    if len(vertex.groups) > 0
)

if weighted == 0:
    raise RuntimeError("Skinning weights not preserved.")

body.data = clean_mesh

for modifier in list(body.modifiers):

    if modifier.name in mask_names:

        body.modifiers.remove(modifier)

    else:

        modifier.show_viewport = states[modifier.name]

bpy.context.view_layer.update()

print("[OK] Body masks baked.")
print("[OK] Skinning weights preserved:", weighted)
print("[OK] Armature modifier preserved.")

print("[OK] Main human body preserved.")
print("[OK] Low-poly auxiliary body excluded.")

print("[OK] Excluding duplicate body:", excluded_body)

for obj in scene.objects:

    if obj.name == excluded_body:
        continue
    if obj.type in {'MESH','CURVE','FONT','SURFACE'} and (
        belongs(obj) or obj.name.startswith("Roberto_")):
        obj.hide_set(False)
        obj.select_set(True)
        selected.append(obj.name)
if not selected:
    raise RuntimeError("No character meshes selected.")
output.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(output),export_format='GLB',
    use_selection=True,export_animations=True,
    export_animation_mode='ACTIONS',export_force_sampling=False,export_nla_strips=False,
    export_anim_slide_to_zero=True,export_frame_range=True,
    export_def_bones=False,export_skins=True,export_yup=True)
if not output.is_file():
    raise RuntimeError("Export failed.")
print("[ROBERTO] GLB:",output)
print("[ROBERTO] Meshes:",selected)
print("[ROBERTO] Duration:",(last-first)/fps)
print("[ROBERTO] Source blend unchanged.")
