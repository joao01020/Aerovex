extends Camera3D

func _ready() -> void:
    var npc := get_parent().get_node_or_null("Lorena") as Node3D

    if npc == null:
        push_warning("Lorena não encontrada")
        return

    global_position = npc.global_position + Vector3(6, 3.5, 7)
    look_at(npc.global_position + Vector3(0, 1.0, 0), Vector3.UP)
