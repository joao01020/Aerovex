extends Node3D

const Schedule = preload("res://scripts/npcs/npc_schedule.gd")

const AUGUSTO_SCENE = preload(
    "res://scenes/npcs/npc_augusto.tscn"
)

const START_HOUR := 23.0
const END_HOUR := 1.0

const DESPAWN_DISTANCE := 15.0
const SEEN_DISTANCE := 25.0
const DESPAWN_DELAY := 5.0
const CHECK_INTERVAL := 0.25

var spawn_point: Marker3D

var npc_scene: PackedScene = AUGUSTO_SCENE
var npc_name := "Augusto"
var npc_scene_path := ""

var start_hour := START_HOUR
var end_hour := END_HOUR

var force_spawn := false
var intro_only := false
var intro_checked := false
var intro_spawned := false
var intro_finished := false
var intro_elapsed := 0.0

var intro_min_stay := 40.0
var intro_leave_distance := 18.0
var intro_hidden_delay := 8.0

var atmosphere: Node
var player: Node3D
var npc: CharacterBody3D

var spawned_this_period := false
var player_has_seen := false

var hidden_time := 0.0
var check_elapsed := 0.0


func _physics_process(delta: float) -> void:
    check_elapsed += delta

    if check_elapsed < CHECK_INTERVAL:
        return

    var elapsed := check_elapsed
    check_elapsed = 0.0

    if not resolve_dependencies():
        return

    if intro_only:
        update_intro(elapsed)
        return

    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return

    var hour := float(atmosphere.get("current_hour"))

    var scheduled := Schedule.is_active(
        hour,
        start_hour,
        end_hour
    )

    if not scheduled:
        spawned_this_period = false

    if is_instance_valid(npc):
        if scheduled:
            spawned_this_period = true

        update_npc(camera, scheduled, elapsed)
        return

    if scheduled and not spawned_this_period:
        if not is_visible_at(
            camera,
            spawn_point.global_position
        ):
            spawn_npc()


func resolve_dependencies() -> bool:
    var world := get_tree().current_scene

    if world == null:
        return false

    if not is_instance_valid(atmosphere):
        atmosphere = world.find_child(
            "Atmosphere", true, false
        )

        if atmosphere == null:
            for node in world.find_children("*", "", true, false):
                if node.has_method("get_world_time"):
                    atmosphere = node
                    break

    if not is_instance_valid(player):
        player = world.find_child(
            "Player", true, false
        ) as Node3D

    return (
        atmosphere != null
        and player != null
        and is_instance_valid(spawn_point)
    )


func spawn_npc() -> void:
    var packed_scene: PackedScene = npc_scene

    if not npc_scene_path.is_empty():
        packed_scene = load(npc_scene_path) as PackedScene

    if packed_scene == null:
        push_error("[NPCManager] Failed to load " + npc_name)
        return

    npc = packed_scene.instantiate() as CharacterBody3D

    npc.name = npc_name
    npc.transform = spawn_point.transform

    get_parent().add_child(npc)

    spawned_this_period = true
    player_has_seen = false
    hidden_time = 0.0

    print("[NPCManager] ", npc_name, " arrived at ", atmosphere.get_world_time())


func update_npc(
    camera: Camera3D,
    scheduled: bool,
    elapsed: float
) -> void:
    var distance := player.global_position.distance_to(
        npc.global_position
    )

    var visible := is_visible_at(
        camera,
        npc.global_position
    )

    if visible and distance <= SEEN_DISTANCE:
        if not player_has_seen:
            print("[NPCManager] Player noticed ", npc_name, ".")

        player_has_seen = true

    var can_leave := (
        player_has_seen
        and distance >= DESPAWN_DISTANCE
        and not visible
    )

    if not scheduled and not visible:
        can_leave = true

    if can_leave:
        hidden_time += elapsed
    else:
        hidden_time = 0.0

    if hidden_time >= DESPAWN_DELAY:
        despawn_npc()


func is_visible_at(
    camera: Camera3D,
    position_value: Vector3
) -> bool:
    var excluded: Array[RID] = []

    if player is CollisionObject3D:
        excluded.append(player.get_rid())

    if is_instance_valid(npc):
        excluded.append(npc.get_rid())

    for height in [0.3, 0.9, 1.6]:
        var target := position_value + Vector3(
            0.0, float(height), 0.0
        )

        if not camera.is_position_in_frustum(target):
            continue

        var query := PhysicsRayQueryParameters3D.create(
            camera.global_position,
            target
        )

        query.exclude = excluded

        var result := get_world_3d().direct_space_state.intersect_ray(
            query
        )

        if result.is_empty():
            return true

    return false


func despawn_npc() -> void:
    if is_instance_valid(npc):
        npc.queue_free()
        npc = null

    hidden_time = 0.0
    player_has_seen = false

    if npc_name == "Augusto":
        print("[NPCManager] Augusto finished smoking and left.")
    else:
        print("[NPCManager] ", npc_name, " left.")


func update_intro(elapsed: float) -> void:
    if intro_finished:
        return

    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return

    var hour := float(atmosphere.get("current_hour"))

    var scheduled := Schedule.is_active(
        hour,
        start_hour,
        end_hour
    )

    if not intro_checked:
        intro_checked = true

        if not scheduled and not force_spawn:
            finish_intro()
            return

    if not intro_spawned:
        if not scheduled and not force_spawn:
            finish_intro()
            return

        if not force_spawn and is_visible_at(
            camera,
            spawn_point.global_position
        ):
            return

        spawn_npc()

        if not is_instance_valid(npc):
            finish_intro()
            return

        intro_spawned = true
        intro_elapsed = 0.0
        hidden_time = 0.0

        print("[NPCIntro] ", npc_name, " started.")
        return

    if not is_instance_valid(npc):
        finish_intro()
        return

    intro_elapsed += elapsed

    var distance := player.global_position.distance_to(
        npc.global_position
    )

    var visible := is_visible_at(
        camera,
        npc.global_position
    )

    if visible and distance <= SEEN_DISTANCE:
        if not player_has_seen:
            print("[NPCIntro] Player noticed ", npc_name)

        player_has_seen = true

    var can_leave := (
        intro_elapsed >= intro_min_stay
        and player_has_seen
        and distance >= intro_leave_distance
        and not visible
    )

    if can_leave:
        hidden_time += elapsed
    else:
        hidden_time = 0.0

    if hidden_time >= intro_hidden_delay:
        finish_intro()


func finish_intro() -> void:
    intro_finished = true

    if is_instance_valid(npc):
        despawn_npc()

    npc_scene = null

    set_physics_process(false)

    print("[NPCIntro] ", npc_name, " introduction completed.")
    print("[NPCIntro] Manager processing disabled.")
