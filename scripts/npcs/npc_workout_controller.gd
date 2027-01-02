extends Node3D

signal workout_finished

enum State {
    PREPARING,
    LOWERING,
    PUSH_UP,
    STANDING_UP,
    RESTING,
    SQUAT,
    RECOVERING,
    FINISHED
}

@export var push_up_min: int = 10
@export var push_up_max: int = 15
@export var squat_min: int = 10
@export var squat_max: int = 20

@export var rest_min: float = 15.0
@export var rest_max: float = 25.0

@export var test_mode: bool = false

var state: State = State.PREPARING
var repetitions: int = 0
var target_repetitions: int = 0
var stop_requested: bool = false

var rest_timer: Timer

var animation_lod := preload(
    "res://scripts/npcs/npc_animation_lod.gd"
).new()
var animation_lod_ready: bool = false

@onready var animation_player := find_child(
    "AnimationPlayer", true, false
) as AnimationPlayer


func _ready() -> void:
    if animation_player == null:
        push_error("[Workout] AnimationPlayer missing.")
        return

    var library := animation_player.get_animation_library("")

    if library == null:
        push_error("[Workout] AnimationLibrary missing.")
        return

    var private_library := library.duplicate(true) as AnimationLibrary

    animation_player.remove_animation_library("")
    animation_player.add_animation_library("", private_library)

    var fixed_transitions := {
        "IdleToPushUp": preload(
            "res://assets/npcs/npc_005/animations/idle_to_push_up_fixed.tres"
        ),
        "PushUpToIdle": preload(
            "res://assets/npcs/npc_005/animations/push_up_to_idle_fixed.tres"
        )
    }

    for name in fixed_transitions:
        if private_library.has_animation(name):
            private_library.remove_animation(name)

        private_library.add_animation(
            name,
            fixed_transitions[name].duplicate(true)
        )

        print("[Workout] Fixed transition installed: ", name)

    for name in [
        "Idle",
        "IdleToPushUp",
        "PushUp",
        "PushUpToIdle",
        "AirSquat"
    ]:
        if not animation_player.has_animation(name):
            push_error("[Workout] Missing animation: " + name)
            return

        animation_player.get_animation(name).loop_mode = (
            Animation.LOOP_LINEAR
            if name == "Idle"
            else Animation.LOOP_NONE
        )

    animation_player.animation_finished.connect(
        _on_animation_finished
    )

    rest_timer = Timer.new()
    rest_timer.one_shot = true
    rest_timer.timeout.connect(_on_rest_finished)
    add_child(rest_timer)

    add_to_group("contact_shadow_actor")
    set_meta("contact_shadow_kind", "standing")

    animation_lod.configure(self, animation_player)
    # Active exercises must keep evaluating to emit animation_finished.
    animation_lod.allow_suspend = false
    animation_lod_ready = true

    _rest(State.PREPARING, randf_range(5.0, 10.0))


func _process(delta: float) -> void:
    if not animation_lod_ready:
        return

    var finishing := stop_requested and state != State.FINISHED
    animation_lod.tick(delta, finishing)


func _play(animation_name: StringName) -> void:
    _update_workout_collision(animation_name)
    # Also reset on repeated clips with the same animation name.
    animation_lod.reset_elapsed()
    animation_player.play(animation_name, 0.15)


func _update_workout_collision(animation_name: StringName) -> void:
    var standing := get_node_or_null(
        "WorkoutCollision/Standing"
    ) as CollisionShape3D

    var ground := get_node_or_null(
        "WorkoutCollision/Ground"
    ) as CollisionShape3D

    if standing == null or ground == null:
        return

    var floor_exercise := animation_name in [
        &"IdleToPushUp",
        &"PushUp",
        &"PushUpToIdle"
    ]

    standing.set_deferred("disabled", floor_exercise)
    ground.set_deferred("disabled", not floor_exercise)



func _rest(next_state: State, duration: float) -> void:
    state = next_state

    _play(&"Idle")

    if test_mode:
        duration = minf(duration, 3.0)

    rest_timer.start(duration)


func _on_rest_finished() -> void:
    if stop_requested:
        _finish_workout()
        return

    match state:
        State.PREPARING, State.RECOVERING:
            state = State.LOWERING
            repetitions = 0

            target_repetitions = randi_range(
                push_up_min, push_up_max
            )

            if test_mode:
                target_repetitions = 3

            _play(&"IdleToPushUp")

        State.RESTING:
            state = State.SQUAT
            repetitions = 0

            target_repetitions = randi_range(
                squat_min, squat_max
            )

            if test_mode:
                target_repetitions = 3

            _play(&"AirSquat")


func _on_animation_finished(
    animation_name: StringName
) -> void:

    match state:
        State.LOWERING:
            if animation_name == &"IdleToPushUp":
                state = State.PUSH_UP
                _play(&"PushUp")

        State.PUSH_UP:
            if animation_name != &"PushUp":
                return

            repetitions += 1

            print(
                "[Workout] PushUp ",
                repetitions, "/", target_repetitions
            )

            if repetitions >= target_repetitions or stop_requested:
                state = State.STANDING_UP
                _play(&"PushUpToIdle")
            else:
                _play(&"PushUp")

        State.STANDING_UP:
            if animation_name != &"PushUpToIdle":
                return

            if stop_requested:
                _finish_workout()
            else:
                _rest(
                    State.RESTING,
                    randf_range(rest_min, rest_max)
                )

        State.SQUAT:
            if animation_name != &"AirSquat":
                return

            repetitions += 1

            print(
                "[Workout] Squat ",
                repetitions, "/", target_repetitions
            )

            if stop_requested:
                _finish_workout()
            elif repetitions >= target_repetitions:
                _rest(
                    State.RECOVERING,
                    randf_range(20.0, 40.0)
                )
            else:
                _play(&"AirSquat")


func request_stop() -> void:
    stop_requested = true

    if state in [
        State.PREPARING,
        State.RESTING,
        State.RECOVERING
    ]:
        _finish_workout()


func _finish_workout() -> void:
    if state == State.FINISHED:
        return

    rest_timer.stop()
    state = State.FINISHED

    # Idle no longer drives the workout state machine.
    animation_lod.allow_suspend = true
    _play(&"Idle")

    workout_finished.emit()

    print("[Workout] Training finished.")
