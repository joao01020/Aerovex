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
