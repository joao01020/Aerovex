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
