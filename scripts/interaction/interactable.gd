extends AnimatableBody3D


func get_interaction_prompt() -> String:
    return "[E] Interagir"


func can_interact() -> bool:
    return true


func interact() -> void:
    pass
