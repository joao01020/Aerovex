extends Node3D

const DAVI_SCENE := preload("res://scenes/npcs/npc_davi.tscn")

const TRAINING_POSITION := Vector3(-4.160, 0.200, 0.537)
const FACING_POINT := Vector3(-5.022, 0.200, 0.893)

const START_HOUR := 23.0
const END_HOUR := 23.75

# Spawn before the player reaches the plaza, if outside the camera.
const SPAWN_DISTANCE := 12.0
const DESPAWN_DISTANCE := 50.0
const CHECK_INTERVAL := 1.0
const TEST_FINISH_AFTER := 25.0
const PresenceGuard = preload("res://scripts/npcs/npc_presence_guard.gd")

var davi: Node3D
var elapsed: float = 0.0
var training_finished: bool = false
var stop_requested: bool = false
var test_mode: bool = false
var test_started: bool = false
var test_finish: bool = false
var test_elapsed: float = 0.0

@onready var atmosphere: Node = (
    get_parent().get_node_or_null("Atmosphere")
)


func _ready() -> void:
    test_finish = "--test-davi-finish" in OS.get_cmdline_user_args()
    test_mode = test_finish or "--test-davi-workout" in OS.get_cmdline_user_args()

    print("[DaviRoutine] Initialized.")


func _process(delta: float) -> void:
    elapsed += delta

    if elapsed < CHECK_INTERVAL:
        return

    var check_delta := elapsed
    elapsed = 0.0

    if not is_instance_valid(atmosphere):
        return

    var hour := float(atmosphere.get("current_hour"))

    var training_time := (
        hour >= START_HOUR and hour < END_HOUR
    )

    if test_mode:
        if is_instance_valid(davi):
            test_elapsed += check_delta

        training_time = not test_finish or test_elapsed < TEST_FINISH_AFTER

    if is_instance_valid(davi):
        if not training_time and not stop_requested:
            stop_requested = true
            davi.call("request_stop")

        if training_finished and _safe_visibility(DESPAWN_DISTANCE):
            _despawn()

        return

    if not training_time:
        return

    if test_mode:
        if not test_started:
            _spawn()
        return

    if _safe_visibility(SPAWN_DISTANCE):
        _spawn()


func _safe_visibility(min_distance: float) -> bool:
    var position_to_check := TRAINING_POSITION
    if is_instance_valid(davi):
        position_to_check = davi.global_position

    return PresenceGuard.can_change(
        self, position_to_check, min_distance, 0.9, 2.0
    )


func _spawn() -> void:
    davi = DAVI_SCENE.instantiate() as Node3D
    davi.name = "Davi"

    davi.position = to_local(TRAINING_POSITION)

    var direction := FACING_POINT - TRAINING_POSITION

    davi.rotation.y = atan2(
        direction.x,
        direction.z
    )

    davi.set("test_mode", test_mode)

    davi.connect(
        "workout_finished",
        _on_training_finished
    )

    training_finished = false
    stop_requested = false
    test_started = true
    test_elapsed = 0.0

    add_child(davi)

    print("[DaviRoutine] Training started.")
    print("[DaviRoutine] Position: ", davi.global_position)


func _on_training_finished() -> void:
    training_finished = true

    print("[DaviRoutine] Waiting for safe removal.")


func _despawn() -> void:
    davi.queue_free()
    davi = null

    training_finished = false
    stop_requested = false

    print("[DaviRoutine] Davi returned home.")
    print("[NPC Lifecycle] Davi DESPAWNED.")
