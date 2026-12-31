extends StaticBody3D


func _get_broadcast() -> Node:
    var broadcast := get_node_or_null("CityNewsBroadcast")
    if is_instance_valid(broadcast) and not broadcast.is_queued_for_deletion():
        return broadcast
    return null


func can_interact() -> bool:
    return _get_broadcast() != null


func get_interaction_prompt() -> String:
    var broadcast := _get_broadcast()
    if broadcast == null:
        return ""

    if bool(broadcast.get("radio_enabled")):
        return "[E] Desligar rádio"

    return "[E] Ligar rádio"


func interact() -> void:
    var broadcast := _get_broadcast()
    if broadcast == null:
        return

    broadcast.call(
        "set_radio_enabled",
        not bool(broadcast.get("radio_enabled"))
    )
    var point := get_node_or_null("InteractionPoint")
    if is_instance_valid(point):
        point.call("suppress_for", 0.8)

# Aerovex interaction point V1
@onready var _interaction_point_setup: bool = _queue_interaction_point()

func _queue_interaction_point() -> bool:
    call_deferred("_install_interaction_point")
    return true

func _install_interaction_point() -> void:
    if not is_inside_tree() or has_node("InteractionPoint"):
        return
    var point := preload("res://scripts/ui/interaction_point.gd").new()
    point.name = "InteractionPoint"
    add_child(point)
    point.configure_point(self, "radio")
