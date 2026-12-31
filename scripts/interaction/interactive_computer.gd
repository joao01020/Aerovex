extends "res://scripts/interaction/interactable.gd"


func get_interaction_prompt() -> String:
    return "[E] Usar computador"


func can_interact() -> bool:
    var desktop := get_tree().get_first_node_in_group(
        "computer_desktop"
    )

    return is_instance_valid(desktop)


func interact() -> void:
    var desktop := get_tree().get_first_node_in_group(
        "computer_desktop"
    )

    if is_instance_valid(desktop):
        desktop.call("open_desktop")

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
    point.configure_point(self, "computer")
