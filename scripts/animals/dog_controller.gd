extends CharacterBody3D

@export var dog_model: PackedScene = preload(
    "res://assets/models/animals/golden_retriever/golden-retriever.glb"
)

enum State {
    IDLE,
    WALKING,
    SITTING
}

@export var walk_speed: float = 0.85
@export var territory_radius: float = 75.0
@export var turn_speed: float = 4.0
@export var model_yaw_offset: float = PI

var model: Node3D
var animation_player: AnimationPlayer

var state: State = State.IDLE
var state_timer: float = 0.0
var territory_center: Vector3
var destination: Vector3

var rng := RandomNumberGenerator.new()


func _ready() -> void:
    rng.randomize()

    territory_center = global_position
    destination = territory_center

    model = dog_model.instantiate() as Node3D
    add_child(model)
    enable_vertex_colors(model)
    model.rotation.y = model_yaw_offset

    animation_player = find_animation_player(model)

    if animation_player == null:
        push_error("Dog animation player not found.")
        return

    print("Dog animations: ", animation_player.get_animation_list())

    for animation_name in ["Idle", "Walk", "Sit"]:
        if animation_player.has_animation(animation_name):
            animation_player.get_animation(
                animation_name
            ).loop_mode = Animation.LOOP_LINEAR

    enter_idle()


func find_animation_player(node: Node) -> AnimationPlayer:
    if node is AnimationPlayer:
        return node as AnimationPlayer

    for child in node.get_children():
        var result := find_animation_player(child)

        if result != null:
            return result

    return null


func play_animation(animation_name: String) -> void:
    if animation_player == null:
        return

    if animation_player.has_animation(animation_name):
        animation_player.play(animation_name, 0.25)


func enter_idle() -> void:
    state = State.IDLE
    if rng.randf() < 0.30:
        state_timer = rng.randf_range(25.0, 90.0)
    else:
        state_timer = rng.randf_range(3.0, 12.0)
    play_animation("Idle")


func enter_sitting() -> void:
    face_open_space()
    state = State.SITTING
    state_timer = rng.randf_range(10.0, 60.0)
    play_animation("Sit")


func is_direction_clear(direction: Vector3, distance: float) -> bool:
    return not test_move(
        global_transform,
        direction * distance
    )


func face_open_space() -> void:
    var best_direction := Vector3.ZERO
    var best_score := -1.0

    for index in range(12):
        var angle := TAU * float(index) / 12.0
        var direction := Vector3(cos(angle), 0.0, sin(angle))
        var score := 0.0

        for distance in [0.75, 1.5, 3.0, 5.0]:
            if not is_direction_clear(direction, distance):
                break

            score = distance

        if score > best_score:
            best_score = score
            best_direction = direction

    if best_score > 0.0:
        rotation.y = atan2(
            -best_direction.x,
            -best_direction.z
        )


func is_inside_residential_area(location: Vector3) -> bool:
    return (
        location.x >= 24.0
        and location.x <= 82.0
        and location.z >= -46.0
        and location.z <= 46.0
    )


func choose_destination() -> void:
    for attempt in range(12):
        var angle := rng.randf_range(0.0, TAU)
        var distance: float
        var choice := rng.randf()

        if choice < 0.45:
            distance = rng.randf_range(2.0, 8.0)
        elif choice < 0.80:
            distance = rng.randf_range(8.0, 25.0)
        else:
            distance = rng.randf_range(25.0, territory_radius)

        var candidate := global_position + Vector3(
            cos(angle) * distance,
            0.0,
            sin(angle) * distance
        )

        var territory_offset := candidate - territory_center
        territory_offset.y = 0.0

        if territory_offset.length() > territory_radius:
            continue

        if not is_inside_residential_area(candidate):
            continue

        var direction := candidate - global_position
        direction.y = 0.0

        var travel_distance := direction.length()

        if travel_distance < 0.8:
            continue

        direction = direction.normalized()

        if not is_direction_clear(direction, travel_distance + 0.6):
            continue

        destination = candidate
        state = State.WALKING
        state_timer = travel_distance / walk_speed + 8.0
        play_animation("Idle")
        return

    enter_idle()


func update_behavior(delta: float) -> void:
    state_timer -= delta

    match state:
        State.IDLE:
            if state_timer <= 0.0:
                if rng.randf() < 0.25:
                    enter_sitting()
                else:
                    choose_destination()

        State.SITTING:
            if state_timer <= 0.0:
                enter_idle()

        State.WALKING:
            update_walking(delta)


func update_walking(delta: float) -> void:
    var direction := destination - global_position
    direction.y = 0.0

    if direction.length() < 0.25 or state_timer <= 0.0:
        enter_idle()
        return

    direction = direction.normalized()

    var target_rotation := atan2(
        -direction.x,
        -direction.z
    )

    rotation.y = lerp_angle(
        rotation.y,
        target_rotation,
        minf(turn_speed * delta, 1.0)
    )

    var forward := -global_transform.basis.z.normalized()

    if forward.dot(direction) < 0.9:
        play_animation("Idle")
        return

    var motion := direction * walk_speed * delta

    if test_move(global_transform, motion):
        choose_destination()
        return

    if animation_player != null:
        if animation_player.current_animation != "Walk":
            play_animation("Walk")

    velocity.x = direction.x * walk_speed
    velocity.z = direction.z * walk_speed


func _physics_process(delta: float) -> void:
    velocity.x = 0.0
    velocity.z = 0.0

    if not is_on_floor():
        velocity.y -= 9.8 * delta
    else:
        velocity.y = 0.0
        update_behavior(delta)

    move_and_slide()


func enable_vertex_colors(node: Node) -> void:
    if node is MeshInstance3D and node.mesh != null:
        for index in range(node.mesh.get_surface_count()):
            var material = node.get_active_material(index)

            if material is StandardMaterial3D:
                var arrays = node.mesh.surface_get_arrays(index)
                var colors = arrays[Mesh.ARRAY_COLOR]

                if colors != null and colors.size() > 0:
                    var colored_material := material.duplicate() as StandardMaterial3D
                    colored_material.vertex_color_use_as_albedo = true
                    node.set_surface_override_material(index, colored_material)

    for child in node.get_children():
        enable_vertex_colors(child)
