extends CharacterBody3D

const StepClimber = preload(
    "res://scripts/physics/character_step_climber.gd"
)


@export_group("Companion")
@export var companion_target_path: NodePath
@export var companion_side: float = 1.15
@export var companion_back: float = 1.0
@export var companion_max_speed: float = 2.0
@export var companion_acceleration: float = 3.0

var companion: CharacterBody3D
var companion_speed: float = 0.0
var companion_heading := Vector3.FORWARD * -1.0
var companion_moving: bool = false

var companion_override_enabled: bool = false
var companion_override_target := Vector3.ZERO


func set_companion_destination(target: Vector3) -> void:
    companion_override_target = target
    companion_override_enabled = true


func clear_companion_destination() -> void:
    companion_override_enabled = false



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

var animation_lod := preload(
    "res://scripts/npcs/npc_animation_lod.gd"
).new()
var animation_lod_force_full: bool = false


var state: State = State.IDLE
var state_timer: float = 0.0
var territory_center: Vector3
var destination: Vector3

var rng := RandomNumberGenerator.new()


func _ready() -> void:
    if not companion_target_path.is_empty():
        floor_snap_length = 0.35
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

    if not companion_target_path.is_empty():
        animation_lod.configure(self, animation_player)
        animation_lod.allow_suspend = true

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

        if companion_target_path.is_empty():
            update_behavior(delta)
        else:
            _update_companion(delta)

    StepClimber.try_step(self, delta, 0.25)
    move_and_slide()

    if not companion_target_path.is_empty():
        _update_companion_animation()
        animation_lod.tick(delta, animation_lod_force_full)


func _update_companion(delta: float) -> void:
    if not is_instance_valid(companion):
        companion = get_node_or_null(
            companion_target_path
        ) as CharacterBody3D

        if companion == null:
            companion_speed = 0.0
            return

        companion_heading = companion.global_basis.z.normalized()
        companion_heading.y = 0.0
        companion_heading = companion_heading.normalized()

    var owner_velocity := companion.get_real_velocity()
    owner_velocity.y = 0.0

    var owner_speed := owner_velocity.length()

    # Mantem a ultima direcao da caminhada quando
    # Lorena esta parada ou girando.
    if owner_speed > 0.12:
        companion_heading = owner_velocity.normalized()

    var side_direction := Vector3(
        companion_heading.z,
        0.0,
        -companion_heading.x
    )

    var target := (
        companion.global_position
        + side_direction * companion_side
        - companion_heading * companion_back
    )

    if companion_override_enabled:
        target = companion_override_target

    var direction := target - global_position
    direction.y = 0.0

    var distance := direction.length()

    # Evita pequenas movimentacoes constantes.
    if distance < 0.18:
        companion_moving = false
        companion_speed = 0.0
        return

    if not companion_moving and distance < 0.40:
        return

    companion_moving = true
    direction = direction.normalized()

    # O cachorro original utiliza -Z como frente.
    var target_rotation := atan2(
        -direction.x,
        -direction.z
    )

    rotation.y = rotate_toward(
        rotation.y,
        target_rotation,
        turn_speed * delta
    )

    var angle_error := absf(
        angle_difference(rotation.y, target_rotation)
    )

    if angle_error > 0.45:
        companion_speed = move_toward(
            companion_speed,
            0.0,
            companion_acceleration * delta
        )
        return

    var desired_speed := minf(
        companion_max_speed,
        owner_speed + distance * 0.9
    )

    var braking_speed := sqrt(
        2.0 * companion_acceleration
        * maxf(distance - 0.15, 0.0)
    )

    desired_speed = minf(
        desired_speed,
        braking_speed
    )

    companion_speed = move_toward(
        companion_speed,
        desired_speed,
        companion_acceleration * delta
    )

    var forward := -global_basis.z.normalized()
    forward.y = 0.0
    forward = forward.normalized()

    var motion := forward * companion_speed * delta



    velocity.x = forward.x * companion_speed
    velocity.z = forward.z * companion_speed


func _update_companion_animation() -> void:
    if animation_player == null:
        return

    var real_velocity := get_real_velocity()

    var speed := Vector2(
        real_velocity.x,
        real_velocity.z
    ).length()

    if speed > 0.05:
        state = State.WALKING

        if animation_player.current_animation != "Walk":
            play_animation("Walk")

        animation_player.speed_scale = clampf(
            speed / maxf(walk_speed, 0.1),
            0.4,
            2.0
        )

    else:
        state = State.IDLE

        if animation_player.current_animation != "Idle":
            play_animation("Idle")

        animation_player.speed_scale = 1.0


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
