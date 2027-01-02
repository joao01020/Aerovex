extends AnimatableBody3D

signal movement_completed(opened: bool)

const OPEN_SOUND := preload(
    "res://assets/audio/interactions/doors/door_open.wav"
)

const CLOSE_SOUND := preload(
    "res://assets/audio/interactions/doors/door_close.wav"
)

var is_open: bool = false
var moving: bool = false
var audio: AudioStreamPlayer3D


func _ready() -> void:
    add_to_group("lorena_home_door")

    var mesh := BoxMesh.new()
    mesh.size = Vector3(1.12, 2.12, 0.07)

    var material := preload(
        "res://assets/materials/environment/door_wood.tres"
    ).duplicate() as StandardMaterial3D

    material.albedo_color = Color("#806a55")
    material.vertex_color_use_as_albedo = false

    mesh.material = material

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.position = Vector3(0.56, 0, 0)
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(visual)

    var shape := BoxShape3D.new()
    shape.size = mesh.size

    var collider := CollisionShape3D.new()
    collider.shape = shape
    collider.position = visual.position
    add_child(collider)

    var handle_mesh := BoxMesh.new()
    handle_mesh.size = Vector3(0.14, 0.035, 0.06)

    var handle_material := StandardMaterial3D.new()
    handle_material.albedo_color = Color("#777d80")
    handle_mesh.material = handle_material

    var handle := MeshInstance3D.new()
    handle.mesh = handle_mesh
    handle.position = Vector3(0.95, -0.06, -0.07)
    add_child(handle)

    audio = AudioStreamPlayer3D.new()
    audio.volume_db = -3.0
    audio.max_distance = 15.0
    add_child(audio)


func move_door(opening: bool) -> void:
    if moving or opening == is_open:
        return

    moving = true

    audio.stream = OPEN_SOUND if opening else CLOSE_SOUND
    audio.play()

    var target := deg_to_rad(-95.0) if opening else 0.0

    var tween := create_tween()
    tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    tween.set_trans(Tween.TRANS_SINE)
    tween.set_ease(Tween.EASE_IN_OUT)

    tween.tween_property(
        self,
        "rotation:y",
        target,
        0.65
    )

    tween.finished.connect(
        func():
            is_open = opening
            moving = false
            movement_completed.emit(opening)
            print("[LorenaHome] Door open=", opening)
    )


func _test_open_door() -> void:
    await get_tree().create_timer(2.0, false).timeout
    move_door(true)
