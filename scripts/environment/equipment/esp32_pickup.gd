extends "res://scripts/interaction/interactable.gd"

signal collected(item_id: String)

const ITEM_ID: String = "board-001"

var inventory: Node
var collected_item: bool = false


func configure(player_inventory: Node) -> void:
    inventory = player_inventory


func _ready() -> void:
    call_deferred("_install_collectible_brackets")
    create_geometry()
    create_collision()


func create_material(
    color: String,
    metallic: float = 0.0
) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()

    material.albedo_color = Color(color)
    material.metallic = metallic
    material.roughness = 0.55

    return material


func create_geometry() -> void:
    var pcb := create_material("#182b25")
    var metal := create_material("#b8c2c7", 0.8)
    var plastic := create_material("#171b20")
    var gold := create_material("#c5a45b", 0.7)

    # Main circuit board.
    create_part(
        Vector3(0.028, 0.002, 0.055),
        Vector3.ZERO,
        pcb
    )

    # ESP32 metal shielding.
    create_part(
        Vector3(0.018, 0.003, 0.020),
        Vector3(0, 0.0025, -0.009),
        metal
    )

    # Antenna.
    create_part(
        Vector3(0.018, 0.001, 0.008),
        Vector3(0, 0.0015, -0.023),
        plastic
    )

    # USB connector.
    create_part(
        Vector3(0.009, 0.004, 0.007),
        Vector3(0, 0.003, 0.025),
        metal
    )

    # USB interface chip.
    create_part(
        Vector3(0.007, 0.002, 0.007),
        Vector3(0, 0.002, 0.012),
        plastic
    )

    # Pin headers.
    for side in [-1.0, 1.0]:
        create_part(
            Vector3(0.003, 0.003, 0.039),
            Vector3(side * 0.012, 0.0025, 0),
            plastic
        )

        for index in range(15):
            create_part(
                Vector3(0.0008, 0.004, 0.0008),
                Vector3(
                    side * 0.012,
                    0.005,
                    -0.018 + index * 0.00254
                ),
                gold
            )

    # Boot and reset buttons.
    for side in [-1.0, 1.0]:
        create_part(
            Vector3(0.004, 0.002, 0.004),
            Vector3(side * 0.008, 0.002, 0.020),
            metal
        )


func create_part(
    dimensions: Vector3,
    offset: Vector3,
    material: StandardMaterial3D
) -> void:
    var part := MeshInstance3D.new()
    var mesh := BoxMesh.new()

    mesh.size = dimensions

    part.mesh = mesh
    part.position = offset
    part.material_override = material

    part.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(part)


func create_collision() -> void:
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = Vector3(0.08, 0.06, 0.10)

    collision.shape = shape
    collision.position.y = 0.03

    add_child(collision)


func get_interaction_prompt() -> String:
    return "[E] Recolher ESP32"


func can_interact() -> bool:
    return (
        not collected_item
        and is_instance_valid(inventory)
        and not inventory.has_equipment(ITEM_ID)
    )


func interact() -> void:
    if not can_interact():
        return

    if not inventory.store_equipment(ITEM_ID):
        return

    collected_item = true

    collected.emit(ITEM_ID)

    print("[Equipment] ESP32 collected.")

    queue_free()


func resolve_inventory() -> void:
    var scene := get_tree().current_scene

    if scene == null:
        push_error("[Equipment] Current scene unavailable.")
        return

    var player_inventory := scene.find_child(
        "PlayerInventory",
        true,
        false
    )

    if player_inventory == null:
        push_error("[Equipment] PlayerInventory not found.")
        return

    configure(player_inventory)

    if inventory.has_equipment(ITEM_ID):
        queue_free()
        return

    print("[Equipment] ESP32 ready for collection.")

# Collectible brackets V1
func _install_collectible_brackets() -> void:
    if not is_inside_tree() or has_node("CollectibleBrackets"):
        return
    var marker := preload("res://scripts/ui/collectible_brackets.gd").new()
    marker.name = "CollectibleBrackets"
    add_child(marker)
    marker.configure(self)
