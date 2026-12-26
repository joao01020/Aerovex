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

var atmosphere: Node
var player: Node3D
var augusto: CharacterBody3D

var spawned_this_night := false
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

    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return

    var hour := float(atmosphere.get("current_hour"))

    var scheduled := Schedule.is_active(
        hour,
        START_HOUR,
        END_HOUR
    )

    if not scheduled:
        spawned_this_night = false

    if is_instance_valid(augusto):
        if scheduled:
            spawned_this_night = true

        update_augusto(camera, scheduled, elapsed)
        return

    if scheduled and not spawned_this_night:
        if not is_visible_at(
            camera,
            spawn_point.global_position
        ):
            spawn_augusto()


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


func spawn_augusto() -> void:
    augusto = AUGUSTO_SCENE.instantiate() as CharacterBody3D

    augusto.name = "Augusto"
    augusto.transform = spawn_point.transform

    get_parent().add_child(augusto)

    spawned_this_night = true
    player_has_seen = false
    hidden_time = 0.0

    print("[NPCManager] Augusto arrived at ", atmosphere.get_world_time())


func update_augusto(
    camera: Camera3D,
    scheduled: bool,
    elapsed: float
) -> void:
    var distance := player.global_position.distance_to(
        augusto.global_position
    )

    var visible := is_visible_at(
        camera,
        augusto.global_position
    )

    if visible and distance <= SEEN_DISTANCE:
        if not player_has_seen:
            print("[NPCManager] Player noticed Augusto.")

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
        despawn_augusto()


func is_visible_at(
    camera: Camera3D,
    position_value: Vector3
) -> bool:
    var excluded: Array[RID] = []

    if player is CollisionObject3D:
        excluded.append(player.get_rid())

    if is_instance_valid(augusto):
        excluded.append(augusto.get_rid())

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


func despawn_augusto() -> void:
    if is_instance_valid(augusto):
        augusto.queue_free()
        augusto = null

    hidden_time = 0.0
    player_has_seen = false

    print("[NPCManager] Augusto finished smoking and left.")
