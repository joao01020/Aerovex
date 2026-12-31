extends Node3D
## Invisible proximity service. No meshes, colliders or per-frame processing.
const Catalog = preload("res://scripts/investigations/interactive_location_catalog.gd")
const MAX_VERTICAL_DISTANCE := 1.5

var locations: Array[Dictionary] = []

func _ready() -> void:
    set_process(false)
    set_physics_process(false)
    locations = Catalog.load_locations()


func get_nearby_location(player: CharacterBody3D) -> String:
    var nearest_id := ""
    var nearest_distance := INF
    for location in locations:
        var center: Vector3 = location["marker_position"]
        var offset := player.global_position - center
        if absf(offset.y) > MAX_VERTICAL_DISTANCE:
            continue
        var distance_squared := Vector2(offset.x, offset.z).length_squared()
        var radius: float = location["interaction_radius"]
        if distance_squared > radius * radius or distance_squared >= nearest_distance:
            continue
        # Check only nearby locations, and only during a physics tick.
        # A wall between the player and the center blocks the interaction.
        var origin := player.global_position + Vector3.UP
        var target := center + Vector3.UP
        if origin.distance_squared_to(target) > 0.01:
            var query := PhysicsRayQueryParameters3D.create(origin, target)
            query.exclude = [player.get_rid()]
            query.collide_with_areas = false
            if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
                continue
        nearest_id = str(location["id"])
        nearest_distance = distance_squared
    return nearest_id
