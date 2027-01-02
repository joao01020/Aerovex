extends CharacterBody3D

const StepClimber = preload(
    "res://scripts/physics/character_step_climber.gd"
)


signal route_finished

@export var route_loop: bool = true
@export var route_pause_indices: PackedInt32Array
var route_paused: bool = false

enum State {
    IDLE,
    WALKING,
    WAITING,
    TURNING,
    COMPLETE
}

@export var walk_speed: float = 1.25
@export var acceleration: float = 4.0
@export var rotation_speed: float = 2.5
@export var arrival_distance: float = 0.35
@export var wait_min: float = 3.0
@export var wait_max: float = 7.0

@export var route_points: PackedVector3Array = PackedVector3Array([
    Vector3(0, 0, 5),
    Vector3(0, 0, 0)
])


var state: State = State.IDLE
var route_index: int = 0
var wait_remaining: float = 0.0
var origin: Vector3
var current_speed: float = 0.0

@export var obstacle_avoidance_enabled: bool = true

var obstacle_avoidance := preload(
    "res://scripts/npcs/npc_obstacle_avoidance.gd"
).new()

var animation_lod := preload(
    "res://scripts/npcs/npc_animation_lod.gd"
).new()
var animation_lod_force_full: bool = false

var turn_controller := preload(
    "res://scripts/npcs/npc_turn_controller.gd"
).new()

const WALK_REFERENCE_SPEED: float = 1.54
const TURN_THRESHOLD: float = 0.18
const ANIMATION_BLEND: float = 0.25

@onready var animation_player: AnimationPlayer = (
    find_child("AnimationPlayer", true, false)
    as AnimationPlayer
)


func _ready() -> void:
    origin = global_position

    add_to_group("contact_shadow_actor")
    set_meta("contact_shadow_kind", "standing")

    if animation_player == null:
        set_physics_process(false)
        return

    if not _install_fixed_walking():
        set_physics_process(false)
        return

    animation_player.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR

    wait_remaining = randf_range(wait_min, wait_max)

    turn_controller.configure(self, animation_player)
    animation_lod.configure(self, animation_player)
    animation_lod.allow_suspend = true

    animation_player.play("Idle")


func _physics_process(delta: float) -> void:
    var was_turning := state == State.TURNING

    match state:
        State.IDLE, State.WAITING:
            current_speed = move_toward(
                current_speed, 0.0, acceleration * delta
            )

            wait_remaining -= delta

            if wait_remaining <= 0.0:
                state = State.WALKING

        State.WALKING:
            if route_paused:
                current_speed = move_toward(
                    current_speed,
                    0.0,
                    acceleration * delta
                )
            else:
                _update_walking(delta)

        State.COMPLETE:
            current_speed = 0.0

        State.TURNING:
            current_speed = 0.0
            rotation.y = turn_controller.step(delta)

            if turn_controller.finished:
                state = State.WALKING

    var forward := Vector3(
        sin(rotation.y), 0.0, cos(rotation.y)
    )

    velocity.x = forward.x * current_speed
    velocity.z = forward.z * current_speed

    if not is_on_floor():
        velocity.y -= 9.8 * delta
    else:
        velocity.y = 0.0

    StepClimber.try_step(self, delta, 0.3)
    move_and_slide()

    if not was_turning and state != State.TURNING:
        _update_animation(delta)

        animation_lod.tick(delta, animation_lod_force_full)
    else:
        # TurnController alone advances the same AnimationPlayer during turns.
        # Never pass accumulated walking time into its synchronized turn.
        animation_lod.reset_elapsed()


func _update_walking(delta: float) -> void:
    if route_points.is_empty():
        state = State.IDLE
        wait_remaining = 5.0
        current_speed = 0.0
        return

    var target := origin + route_points[route_index]
    var direction := target - global_position
    direction.y = 0.0

    var distance := direction.length()

    if distance <= 0.15:
        current_speed = 0.0

        if not route_loop and route_index >= route_points.size() - 1:
            state = State.COMPLETE
            route_finished.emit()
            return

        var arrived_index := route_index

        route_index = (route_index + 1) % route_points.size()

        if route_loop or route_pause_indices.has(arrived_index):
            wait_remaining = randf_range(wait_min, wait_max)
        else:
            wait_remaining = 0.0

        state = State.WAITING
        return

    direction = direction.normalized()

    if obstacle_avoidance_enabled:
        direction = obstacle_avoidance.get_direction(
            self,
            target,
            delta
        )

        if direction.length_squared() < 0.001:
            current_speed = move_toward(
                current_speed,
                0.0,
                acceleration * delta
            )
            return

    var target_angle := atan2(direction.x, direction.z)

    var turn_delta := angle_difference(
        rotation.y, target_angle
    )

    if current_speed <= 0.08 and absf(turn_delta) > 0.30:
        if turn_controller.begin(rotation.y, turn_delta):
            current_speed = 0.0
            state = State.TURNING
            return

    rotation.y = rotate_toward(
        rotation.y,
        target_angle,
        rotation_speed * delta
    )

    var angle_error := absf(
        angle_difference(rotation.y, target_angle)
    )

    # Vira antes de iniciar a caminhada.
    if angle_error > TURN_THRESHOLD:
        current_speed = move_toward(
            current_speed, 0.0, acceleration * delta
        )
        return

    # Desacelera ao se aproximar do destino.
    var braking_speed := sqrt(
        2.0 * acceleration * maxf(distance - 0.12, 0.0)
    )

    var desired_speed := minf(walk_speed, braking_speed)

    current_speed = move_toward(
        current_speed,
        desired_speed,
        acceleration * delta
    )

    current_speed = minf(
        current_speed,
        distance / maxf(delta, 0.001)
    )


func _update_animation(delta: float) -> void:
    var real_velocity := get_real_velocity()
    var speed := Vector2(
        real_velocity.x, real_velocity.z
    ).length()

    var moving := speed > 0.04

    var animation_name: StringName = (
        &"WalkingFixed" if moving else &"Idle"
    )

    if animation_player.current_animation != animation_name:
        animation_player.play(animation_name, ANIMATION_BLEND)

    var desired_rate: float = 1.0

    if moving:
        desired_rate = clampf(
            speed / WALK_REFERENCE_SPEED,
            0.35,
            1.5
        )

    animation_player.speed_scale = lerpf(
        animation_player.speed_scale,
        desired_rate,
        minf(delta * 6.0, 1.0)
    )


func _install_fixed_walking() -> bool:
    var fixed := load(
        "res://assets/npcs/npc_004/animations/walking_in_place_v2.tres"
    ) as Animation

    if fixed == null:
        push_error("[NPC] Fixed Walking missing.")
        return false

    var library := animation_player.get_animation_library("")

    if library == null:
        return false

    var private_library := library.duplicate(true) as AnimationLibrary

    animation_player.remove_animation_library("")
    animation_player.add_animation_library("", private_library)

    if private_library.has_animation("WalkingFixed"):
        private_library.remove_animation("WalkingFixed")

    var animation := fixed.duplicate(true) as Animation
    animation.loop_mode = Animation.LOOP_LINEAR

    private_library.add_animation("WalkingFixed", animation)

    return true


func assign_world_route(
    points: PackedVector3Array,
    pause_indices: PackedInt32Array = PackedInt32Array()
) -> void:

    origin = global_position
    route_points = PackedVector3Array()

    for point in points:
        route_points.append(point - origin)

    route_pause_indices = pause_indices
    route_index = 0
    route_loop = false
    route_paused = false
    current_speed = 0.0
    velocity = Vector3.ZERO
    wait_remaining = 0.0

    obstacle_avoidance.reset()

    state = State.WALKING if not points.is_empty() else State.COMPLETE
