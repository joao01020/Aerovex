extends Node3D

const LORENA_SCENE := preload(
    "res://scenes/npcs/npc_lorena.tscn"
)

const DOG_SCENE := preload(
    "res://scenes/animals/dog.tscn"
)

const START_HOUR := 23.0
const LAST_START_HOUR := 24.0
const CHECK_INTERVAL := 0.25
const DESPAWN_DISTANCE := 15.0
const PresenceGuard = preload("res://scripts/npcs/npc_presence_guard.gd")

const ROUTE: Array[Vector3] = [
    Vector3(65.451, 0.146, -10.295),
    Vector3(55.711, 0.170, -10.771),
    Vector3(52.529, 0.170, -26.250),
    Vector3(40.859, 0.170, -29.054),
    Vector3(23.110, 0.170, -21.665),
    Vector3(13.558, 0.200, -22.616),
    Vector3(9.749, 0.200, -12.955),
    Vector3(11.543, 0.200, 12.992),
    Vector3(11.445, 0.200, 24.785),
    Vector3(13.083, 0.200, 47.097),
    Vector3(23.254, 0.000, 47.898),
    Vector3(35.075, 0.000, 44.531),
    Vector3(39.172, 0.000, 37.016),
    Vector3(49.717, 0.170, 34.766),
    Vector3(62.507, 0.170, 36.473),
    Vector3(72.495, 0.170, 30.543),
    Vector3(72.574, 0.170, 17.520),
    Vector3(62.874, 0.170, 10.145),
    Vector3(56.709, 0.170, -8.492),
    Vector3(60.279, 0.000, -13.771),
    Vector3(65.503, 0.000, -10.396)
]

const HOME_INSIDE := Vector3(65.5, 0.24, -7.0)
const DOG_INSIDE := Vector3(65.5, 0.24, -5.8)
const HOME_OUTSIDE := Vector3(65.477, 0.0, -14.169)

var leaving_home: bool = false
var entering_home: bool = false
var safely_inside: bool = false

const HOME_APPROACH := Vector3(65.5, 0.0, -12.0)
const HOME_THRESHOLD := Vector3(65.5, 0.24, -10.295)

var home_door: Node3D

var lorena: CharacterBody3D
var dog: CharacterBody3D

var started_today: bool = false
var returned_home: bool = false
var waiting_for_dog: bool = false

var last_hour: float = -1.0
var check_elapsed: float = 0.0
var home_wait: float = 0.0
var debug_elapsed: float = 0.0

var test_mode: bool = false
var test_started: bool = false

@onready var atmosphere: Node = (
    get_parent().get_node_or_null("Atmosphere")
)


func _ready() -> void:
    test_mode = "--test-lorena-walk" in OS.get_cmdline_user_args()

    print("[LorenaRoutine] Initialized.")


func _physics_process(delta: float) -> void:
    check_elapsed += delta

    if check_elapsed < CHECK_INTERVAL:
        return

    var elapsed := check_elapsed
    check_elapsed = 0.0

    if is_instance_valid(atmosphere):
        var hour := float(atmosphere.get("current_hour"))

        if last_hour >= 0.0 and hour < last_hour - 12.0:
            started_today = false

        last_hour = hour

    if is_instance_valid(lorena):
        _update_active_walk(elapsed)
        return

    if test_mode:
        if not test_started:
            _start_walk()
        return

    if not is_instance_valid(atmosphere):
        return

    if started_today:
        return

    if last_hour < START_HOUR or last_hour >= LAST_START_HOUR:
        return

    if not _can_spawn():
        return

    _start_walk()


func _initial_heading() -> Vector3:
    var direction := ROUTE[1] - ROUTE[0]
    direction.y = 0.0
    return direction.normalized()


func _dog_spawn_position() -> Vector3:
    var heading := _initial_heading()

    return ROUTE[0] + heading * 1.5


func _find_ground(position: Vector3) -> Dictionary:
    var query := PhysicsRayQueryParameters3D.create(
        position + Vector3.UP * 2.0,
        position - Vector3.UP * 3.0
    )

    query.collision_mask = 1
    query.collide_with_areas = false

    if is_instance_valid(lorena):
        query.exclude = [lorena.get_rid()]

    return get_world_3d().direct_space_state.intersect_ray(query)



func _can_spawn() -> bool:
    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return false

    return (
        not camera.is_position_in_frustum(
            ROUTE[0] + Vector3.UP * 0.8
        )
        and not camera.is_position_in_frustum(
            _dog_spawn_position() + Vector3.UP * 0.4
        )
    )


func _start_walk() -> void:
    var heading := Vector3.FORWARD
    var home := HOME_INSIDE

    lorena = LORENA_SCENE.instantiate() as CharacterBody3D
    lorena.name = "Lorena"

    lorena.position = to_local(
        home + Vector3.UP * 0.05
    )

    lorena.rotation.y = atan2(
        heading.x, heading.z
    )

    var offsets := PackedVector3Array()

    for i in range(1, ROUTE.size()):
        offsets.append(ROUTE[i] - home)

    lorena.set("route_points", offsets)
    lorena.set("route_loop", false)

    # Point 12: pausa durante o passeio.
    lorena.set("route_pause_indices", PackedInt32Array([8]))

    lorena.set("wait_min", 5.0)
    lorena.set("wait_max", 8.0)

    lorena.connect(
        "route_finished",
        _on_route_finished
    )

    add_child(lorena)

    dog = DOG_SCENE.instantiate() as CharacterBody3D
    dog.name = "GoldenRetriever"

    var spawn_position := DOG_INSIDE
    var ground := _find_ground(spawn_position)

    if not ground.is_empty():
        spawn_position = ground["position"] + Vector3.UP * 0.15

        print("[LorenaDog] Ground found: ", ground["collider"])
    else:
        spawn_position.y += 0.5
        push_warning("[LorenaDog] Ground not found.")

    dog.position = to_local(spawn_position)
    dog.collision_mask = lorena.collision_mask

    print("[LorenaDog] Spawn position: ", spawn_position)

    dog.rotation.y = atan2(
        -heading.x, -heading.z
    )

    dog.set(
        "companion_target_path",
        NodePath("../Lorena")
    )

    dog.set("companion_side", 0.25)
    dog.set("companion_back", 1.2)

    add_child(dog)

    # Evitar bloqueio fisico entre dona e cachorro.
    lorena.add_collision_exception_with(dog)
    dog.add_collision_exception_with(lorena)

    leaving_home = true
    _set_home_animation_priority(true)

    home_door = get_tree().get_first_node_in_group(
        "lorena_home_door"
    ) as Node3D

    lorena.set("route_paused", true)
    lorena.set("obstacle_avoidance_enabled", false)

    dog.set("companion_side", 0.0)
    dog.call("set_companion_destination", DOG_INSIDE)

    call_deferred("_leave_home")

    print("[LorenaRoutine] Companion collision exceptions enabled.")
    print("[LorenaRoutine] Departure in 2 seconds.")

    started_today = true
    test_started = true
    returned_home = false
    entering_home = false
    safely_inside = false
    waiting_for_dog = false
    home_wait = 0.0

    print("[LorenaRoutine] Walk started.")


func _update_active_walk(delta: float) -> void:
    if leaving_home or entering_home:
        return

    if not is_instance_valid(dog):
        lorena.set("route_paused", true)
        return

    var separation := dog.global_position - lorena.global_position
    separation.y = 0.0
    var distance := separation.length()

    if safely_inside:
        _try_finish_home(delta)
        return

    if distance > 3.5:
        waiting_for_dog = true
    elif distance < 2.2:
        waiting_for_dog = false

    lorena.set("route_paused", waiting_for_dog)

    if test_mode:
        _debug_walk(delta, distance)

    if returned_home and distance < 2.3:
        entering_home = true
        call_deferred("_enter_home")


func _on_route_finished() -> void:
    if leaving_home or entering_home:
        return

    returned_home = true
    home_wait = 0.0

    print("[LorenaRoutine] Home reached.")



func _debug_walk(delta: float, distance: float) -> void:
    debug_elapsed += delta

    if debug_elapsed < 2.0:
        return

    debug_elapsed = 0.0

    print(
        "[LorenaDebug] State=", lorena.get("state"),
        " Point=", int(lorena.get("route_index")) + 2,
        " Position=", lorena.global_position,
        " Speed=", lorena.get("current_speed"),
        " Floor=", lorena.is_on_floor(),
        " WaitingDog=", waiting_for_dog,
        " DogDistance=", distance,
        " DogPosition=", dog.global_position
    )

    for i in range(lorena.get_slide_collision_count()):
        var collision := lorena.get_slide_collision(i)
        print("[LorenaDebug] Collision: ", collision.get_collider())


func _leave_home() -> void:
    if not is_instance_valid(home_door):
        push_error("[LorenaHome] Door not found.")
        return

    home_door.call("move_door", true)

    while not bool(home_door.get("is_open")):
        await get_tree().physics_frame

    print("[LorenaHome] Leaving residence.")

    lorena.call(
        "assign_world_route",
        PackedVector3Array([
            Vector3(65.5, 0.24, -9.0),
            Vector3(65.5, 0.24, -10.295),
            HOME_OUTSIDE
        ])
    )

    dog.call(
        "set_companion_destination",
        HOME_OUTSIDE + Vector3(0, 0, 1.2)
    )

    while true:
        await get_tree().physics_frame

        if not is_instance_valid(lorena):
            return

        if not is_instance_valid(dog):
            return

        var owner_outside := (
            lorena.global_position.z < -13.8
        )

        var dog_outside := (
            dog.global_position.z < -12.5
        )

        if owner_outside and dog_outside:
            break

    home_door.call("move_door", false)

    dog.set("companion_side", 0.25)
    dog.call("clear_companion_destination")

    lorena.set("obstacle_avoidance_enabled", true)

    var walk_route := PackedVector3Array()

    for i in range(1, ROUTE.size()):
        walk_route.append(ROUTE[i])

    leaving_home = false
    _set_home_animation_priority(false)

    lorena.call(
        "assign_world_route",
        walk_route,
        PackedInt32Array([8])
    )

    print("[LorenaHome] Departure completed.")
    print("[LorenaRoutine] Neighborhood walk started.")


func _horizontal_distance(
    a: Vector3,
    b: Vector3
) -> float:
    return Vector2(a.x - b.x, a.z - b.z).length()


func _wait_for_position(
    actor: Node3D,
    target: Vector3,
    tolerance: float = 0.35
) -> bool:

    var elapsed := 0.0

    while is_instance_valid(actor):
        if _horizontal_distance(
            actor.global_position, target
        ) <= tolerance:
            return true

        await get_tree().physics_frame

        elapsed += get_physics_process_delta_time()

        if elapsed > 30.0:
            push_warning(
                "[LorenaHome] Position timeout: " + str(target)
            )
            return false

    return false


func _wait_for_door(opening: bool) -> bool:
    var elapsed := 0.0

    while is_instance_valid(home_door):
        if not bool(home_door.get("moving")):
            if bool(home_door.get("is_open")) == opening:
                return true

            home_door.call("move_door", opening)

        await get_tree().physics_frame

        elapsed += get_physics_process_delta_time()

        if elapsed > 5.0:
            return false

    return false


func _enter_home() -> void:
    if not is_instance_valid(home_door):
        push_error("[LorenaHome] Door missing.")
        _return_failed()
        return

    print("[LorenaHome] Return started.")
    _set_home_animation_priority(true)

    lorena.set("route_paused", false)
    lorena.set("obstacle_avoidance_enabled", false)

    dog.set("companion_side", 0.0)

    # Alinhar Lorena com a entrada.
    lorena.call(
        "assign_world_route",
        PackedVector3Array([HOME_APPROACH])
    )

    dog.call(
        "set_companion_destination",
        HOME_APPROACH + Vector3(0, 0, -1.2)
    )

    if not await _wait_for_position(lorena, HOME_APPROACH, 0.18):
        _return_failed()
        return

    # Abrir antes de atravessar.
    if not await _wait_for_door(true):
        _return_failed()
        return

    print("[LorenaHome] Entering residence.")

    lorena.call(
        "assign_world_route",
        PackedVector3Array([
            HOME_THRESHOLD,
            HOME_INSIDE
        ])
    )

    if not await _wait_for_position(lorena, HOME_INSIDE, 0.18):
        _return_failed()
        return

    # Cachorro entra pelo centro da porta.
    dog.call(
        "set_companion_destination",
        HOME_THRESHOLD
    )

    if not await _wait_for_position(dog, HOME_THRESHOLD):
        _return_failed()
        return

    dog.call(
        "set_companion_destination",
        DOG_INSIDE
    )

    if not await _wait_for_position(dog, DOG_INSIDE):
        _return_failed()
        return

    # Ambos precisam estar dentro antes de fechar.
    if lorena.global_position.z < -9.0:
        _return_failed()
        return

    if dog.global_position.z < -9.0:
        _return_failed()
        return

    if not await _wait_for_door(false):
        _return_failed()
        return

    lorena.set("route_paused", true)

    entering_home = false
    safely_inside = true
    home_wait = 0.0
    _set_home_animation_priority(false)

    print("[LorenaHome] Both inside. Door closed.")


func _set_home_animation_priority(full: bool) -> void:
    if is_instance_valid(lorena):
        lorena.set("animation_lod_force_full", full)
    if is_instance_valid(dog):
        dog.set("animation_lod_force_full", full)


func _return_failed() -> void:
    _set_home_animation_priority(false)
    if is_instance_valid(lorena):
        lorena.call(
            "assign_world_route",
            PackedVector3Array()
        )
        lorena.set("route_paused", true)

    if is_instance_valid(dog):
        dog.call(
            "set_companion_destination",
            dog.global_position
        )

    # Manter a porta aberta se houver falha na passagem.
    # Nao remover os personagens nem teleportar.
    push_warning("[LorenaHome] Return interrupted. Actors preserved.")


func _try_finish_home(delta: float) -> void:
    home_wait += delta

    if home_wait < 3.0:
        return

    if not safely_inside:
        return

    if not is_instance_valid(lorena) or not is_instance_valid(dog):
        return

    if not is_instance_valid(home_door):
        return
    if bool(home_door.get("is_open")) or bool(home_door.get("moving")):
        return

    # Confirm both actors remain inside and have reached their targets.
    if _horizontal_distance(lorena.global_position, HOME_INSIDE) > 0.5:
        return
    if _horizontal_distance(dog.global_position, DOG_INSIDE) > 0.5:
        return

    if not PresenceGuard.can_change(
        self, lorena.global_position, DESPAWN_DISTANCE, 0.85, 1.25
    ):
        return
    if not PresenceGuard.can_change(
        self, dog.global_position, DESPAWN_DISTANCE, 0.4, 1.25
    ):
        return

    dog.queue_free()
    lorena.queue_free()

    dog = null
    lorena = null

    safely_inside = false
    returned_home = false

    print("[LorenaRoutine] Both returned home.")
    print("[NPC Lifecycle] Lorena + GoldenRetriever DESPAWNED.")
