extends "res://scripts/interaction/interactable.gd"

var lights_enabled: bool = false

var lights: Array[OmniLight3D] = []
var lamp_materials: Array[StandardMaterial3D] = []

var indicator: MeshInstance3D
var indicator_material: StandardMaterial3D


func _ready() -> void:
    update_lighting()


func get_interaction_prompt() -> String:
    if lights_enabled:
        return "[E] Apagar luzes"

    return "[E] Acender luzes"


func interact() -> void:
    lights_enabled = not lights_enabled

    update_lighting()

    print(
        "[Electrical] Residence lights ",
        "ON" if lights_enabled else "OFF"
    )


func update_lighting() -> void:
    for light in lights:
        if is_instance_valid(light):
            light.visible = lights_enabled

    for material in lamp_materials:
        material.emission_enabled = lights_enabled

        material.albedo_color = (
            Color("#fff1cf")
            if lights_enabled
            else Color("#929292")
        )

    if indicator_material != null:
        indicator_material.albedo_color = (
            Color("#63bf85")
            if lights_enabled
            else Color("#454545")
        )
