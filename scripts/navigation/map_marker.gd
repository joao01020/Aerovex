extends RefCounted

enum Type {
    RESIDENCE,
    MISSION,
    SHOP,
    WORKSHOP,
    CUSTOM
}

var marker_id: String
var title: String
var position: Vector3
var marker_type: Type
var color: Color
var always_visible: bool


func _init(
    id: String,
    marker_title: String,
    world_position: Vector3,
    type: Type = Type.CUSTOM,
    marker_color: Color = Color.WHITE,
    persistent: bool = true
) -> void:
    marker_id = id
    title = marker_title
    position = world_position
    marker_type = type
    color = marker_color
    always_visible = persistent


func get_horizontal_distance(
    observer: Vector3
) -> float:
    return Vector2(
        position.x - observer.x,
        position.z - observer.z
    ).length()
