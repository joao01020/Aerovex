extends StaticBody3D


func get_sleep_service() -> Node:
    return get_tree().get_first_node_in_group(
        "sleep_service"
    )


func get_interaction_prompt() -> String:
    return "[E] Dormir até a próxima noite"


func can_interact() -> bool:
    var service := get_sleep_service()

    if not is_instance_valid(service):
        return false

    return service.can_sleep()


func interact() -> void:
    var service := get_sleep_service()

    if not is_instance_valid(service):
        return

    service.request_sleep()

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
    point.configure_point(self, "bed")
