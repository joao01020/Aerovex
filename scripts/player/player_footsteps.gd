extends Node

@export var step_volume_db: float = -10.0
@export var minimum_speed: float = 0.15
@export var stride_multiplier: float = 1.0

var body: CharacterBody3D
var audio: AudioStreamPlayer
var samples: Array[AudioStream] = []
var grass_samples: Array[AudioStream] = []
var previous_grass_sample: int = -1
var terrain_mesh: Node3D
var city: Node3D
var mission_hud: Node
var world_surfaces: Array[Dictionary] = []
var surface_map_ready := false

var previous_position: Vector3
var accumulated_distance: float = 0.0
var was_moving: bool = false
var previous_sample: int = -1


func _ready() -> void:
    body = get_parent() as CharacterBody3D

    if body == null:
        set_physics_process(false)
        return

    previous_position = body.global_position

    process_physics_priority = body.process_physics_priority + 1

    for index in range(1, 12):
        var path := "res://assets/audio/player/footstep_%02d.wav" % index

        var stream := load(path) as AudioStream

        if stream != null:
            samples.append(stream)

    for index in range(1, 7):
        var path := "res://assets/audio/player/grass/footstep_grass_%02d.wav" % index
        if ResourceLoader.exists(path):
            var stream := load(path) as AudioStream
            if stream != null:
                grass_samples.append(stream)

    var world := body.get_parent()
    city = world.get_node_or_null("City") as Node3D
    terrain_mesh = world.get_node_or_null("Terrain/TerrainMesh") as Node3D
    mission_hud = world.get_node_or_null("MissionHUD")

    print("[Footsteps] Grass samples: ", grass_samples.size())

    if samples.is_empty():
        set_physics_process(false)
        return

    audio = AudioStreamPlayer.new()
    audio.name = "FootstepAudio"
    audio.volume_db = step_volume_db

    add_child(audio)

    print("[Footsteps] Loaded samples: ", samples.size())


func _physics_process(delta: float) -> void:
    var current := body.global_position
    var movement := current - previous_position

    previous_position = current
    movement.y = 0.0

    var distance := movement.length()
    var speed := distance / maxf(delta, 0.001)

    if distance > 2.0:
        reset_steps()
        return

    if not body.is_on_floor() or speed < minimum_speed:
        reset_steps()
        return

    var stride := maxf(
        clampf(0.45 + speed * 0.28, 0.55, 1.85)
        * stride_multiplier,
        speed * 0.28
    )

    if not was_moving:
        accumulated_distance = stride * 0.65
        was_moving = true

    accumulated_distance += distance

    if accumulated_distance >= stride:
        accumulated_distance = fmod(accumulated_distance, stride)
        play_step()


func reset_steps() -> void:
    accumulated_distance = 0.0
    was_moving = false


func play_step() -> void:
    var use_grass := not grass_samples.is_empty() and is_grass_surface()
    var pool: Array[AudioStream] = grass_samples if use_grass else samples
    var previous := previous_grass_sample if use_grass else previous_sample

    var index := randi_range(0, pool.size() - 1)

    if index == previous:
        index = (index + 1) % pool.size()

    if use_grass:
        previous_grass_sample = index
    else:
        previous_sample = index

    audio.stream = pool[index]
    audio.pitch_scale = randf_range(0.96, 1.04)
    audio.volume_db = step_volume_db + randf_range(-1.0, 1.0)
    audio.play()


func is_grass_surface() -> bool:
    # The map is generated once by the existing navigation system.
    # No second map or geometry scan is created here.
    if not surface_map_ready and is_instance_valid(mission_hud):
        var navigation: Variant = mission_hud.get("navigation")
        if navigation != null:
            var data: Variant = navigation.get("map_data")
            if data != null:
                world_surfaces = data.world_surfaces
                surface_map_ready = true

    if not is_instance_valid(terrain_mesh):
        terrain_mesh = body.get_parent().get_node_or_null(
            "Terrain/TerrainMesh"
        ) as Node3D

    var floor_node: Node3D
    var best_up := -1.0
    var min_up := cos(body.floor_max_angle)

    # Reuse the most upward-facing collision from the last move_and_slide.
    for i in range(body.get_slide_collision_count()):
        var collision := body.get_slide_collision(i)
        var up := collision.get_normal().dot(Vector3.UP)
        if up >= min_up and up > best_up:
            var collider := collision.get_collider() as Node3D
            if collider != null:
                best_up = up
                floor_node = collider

    # Floor snapping can report is_on_floor without a slide collision.
    # Only in that case, query once at the instant of the footstep.
    if floor_node == null:
        var point := body.global_position
        var query := PhysicsRayQueryParameters3D.create(
            point + Vector3.UP * 0.30,
            point - Vector3.UP * 0.45,
            body.collision_mask,
            [body.get_rid()]
        )
        query.collide_with_areas = false
        var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
        floor_node = hit.get("collider") as Node3D

    if floor_node == null:
        return false

    var point := Vector2(body.global_position.x, body.global_position.z)
    var ground_kind := get_map_surface(point)

    # Most roads are visual surfaces over the original terrain collider.
    var natural_ground := (
        is_instance_valid(terrain_mesh)
        and terrain_mesh.is_ancestor_of(floor_node)
    )

    if natural_ground:
        if ground_kind == 0:
            return false
        return surface_map_ready

    # Park lawns are visual ground over the city pavement collision.
    # Do not treat upper floors or furniture as lawns.
    if (
        ground_kind == 1
        and is_instance_valid(city)
        and floor_node.get_parent() == city
        and absf(body.global_position.y - floor_node.global_position.y) < 0.4
    ):
        return true

    return false


# -1: no mapped surface, 0: paved/other, 1: park lawn.
func get_map_surface(point: Vector2) -> int:
    for i in range(world_surfaces.size() - 1, -1, -1):
        var surface := world_surfaces[i]
        var bounds: Rect2 = surface["bounds"]
        if not bounds.has_point(point):
            continue

        var triangles: PackedVector2Array = surface["triangles"]

        for j in range(0, triangles.size() - 2, 3):
            if point_in_triangle(
                point, triangles[j], triangles[j + 1], triangles[j + 2]
            ):
                var surface_name := String(surface["name"])
                return 1 if surface_name.begins_with("ParkGround") else 0

    return -1


func point_in_triangle(
    p: Vector2, a: Vector2, b: Vector2, c: Vector2
) -> bool:
    var d1 := (b - a).cross(p - a)
    var d2 := (c - b).cross(p - b)
    var d3 := (a - c).cross(p - c)
    var negative := d1 < -0.00001 or d2 < -0.00001 or d3 < -0.00001
    var positive := d1 > 0.00001 or d2 > 0.00001 or d3 > 0.00001
    return not (negative and positive)
