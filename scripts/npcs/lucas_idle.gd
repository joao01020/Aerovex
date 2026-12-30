extends Node3D

@export var pause_distance: float = 30.0
@export var resume_distance: float = 26.0

var player: AnimationPlayer
var idle_animation: StringName
var paused_by_distance: bool = false

func _ready() -> void:
    call_deferred("_stabilize_lucas_hair")
    player = find_child(
        "AnimationPlayer", true, false
    ) as AnimationPlayer

    if player == null:
        push_warning("[Lucas] AnimationPlayer not found")
        return

    for anim in player.get_animation_list():
        if anim != "RESET":
            idle_animation = StringName(anim)
            break

    if idle_animation == &"":
        push_warning("[Lucas] Animation not found")
        return

    player.get_animation(
        idle_animation
    ).loop_mode = Animation.LOOP_LINEAR

    player.play(idle_animation)

    var timer := Timer.new()
    timer.wait_time = 0.75
    timer.timeout.connect(_check_distance)

    add_child(timer)
    timer.start()

    print("[Lucas] Loop active: ", idle_animation)

func _check_distance() -> void:
    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return

    var distance := global_position.distance_to(
        camera.global_position
    )

    if distance > pause_distance and not paused_by_distance:
        player.pause()
        paused_by_distance = true

    elif distance < resume_distance and paused_by_distance:
        player.play(idle_animation)
        paused_by_distance = false


func _stabilize_lucas_hair() -> void:
    var corrected := 0

    for node in find_children("*", "MeshInstance3D", true, false):
        var hair := node as MeshInstance3D

        if hair.mesh == null:
            continue

        var mesh_name := (
            String(hair.name) + " " +
            hair.mesh.resource_name
        ).to_lower()

        if not ("short01" in mesh_name or "hair" in mesh_name):
            continue

        hair.lod_bias = 8.0

        for surface in range(hair.mesh.get_surface_count()):
            var material := hair.get_active_material(surface)

            if material is BaseMaterial3D:
                var fixed := material.duplicate() as BaseMaterial3D

                if fixed.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
                    fixed.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
                    fixed.alpha_scissor_threshold = 0.20

                hair.set_surface_override_material(surface, fixed)

        corrected += 1
        print("[LucasHair] Corrected: ", hair.name)

    if corrected == 0:
        push_warning("[LucasHair] Hair mesh not found")
