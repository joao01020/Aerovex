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
