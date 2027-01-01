extends StaticBody3D

const STATIC_SHADER = preload(
    "res://shaders/tv_static.gdshader"
)

var is_on: bool = false
var tv_screen: MeshInstance3D
var original_material: Material
var static_material: ShaderMaterial


func _initialize_screen() -> bool:
    if is_instance_valid(tv_screen):
        return true

    tv_screen = get_node_or_null("Screen") as MeshInstance3D

    if not is_instance_valid(tv_screen):
        push_warning("[TV] Screen not found.")
        return false

    original_material = tv_screen.material_override

    static_material = ShaderMaterial.new()
    static_material.shader = STATIC_SHADER

    return true


func can_interact() -> bool:
    return _initialize_screen()


func interact() -> void:
    set_power(not is_on)


func set_power(enabled: bool) -> void:
    if not _initialize_screen():
        return

    if is_on == enabled:
        return

    is_on = enabled

    if is_on:
        tv_screen.material_override = static_material
    else:
        tv_screen.material_override = original_material

    print("[TV] Power ", "ON" if is_on else "OFF")


func _tv_interaction_text() -> String:
    if is_on:
        return "[E] Desligar televisão"

    return "[E] Ligar televisão"


func get_interaction_prompt() -> String:
    return _tv_interaction_text()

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
    point.configure_point(self, "tv")
