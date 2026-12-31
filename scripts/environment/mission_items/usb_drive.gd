extends "res://scripts/interaction/interactable.gd"

signal collected(item_id: String)

const ITEM_ID: String = "mission_02_usb"

var inventory: Node
var collection_enabled: bool = false
var collected_item: bool = false


func configure(player_inventory: Node) -> void:
    inventory = player_inventory


func _ready() -> void:
    create_geometry()
    create_collision()


func create_geometry() -> void:
    var body_material := StandardMaterial3D.new()
    body_material.albedo_color = Color("#24282e")
    body_material.roughness = 0.65

    var connector_material := StandardMaterial3D.new()
    connector_material.albedo_color = Color("#b8bec5")
    connector_material.metallic = 0.8
    connector_material.roughness = 0.3

    create_part(
        Vector3(0.025, 0.012, 0.045),
        Vector3.ZERO,
        body_material
    )

    create_part(
        Vector3(0.012, 0.005, 0.016),
        Vector3(0, 0, -0.0305),
        connector_material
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

    shape.size = Vector3(0.12, 0.08, 0.14)

    collision.shape = shape

    add_child(collision)


func set_collection_enabled(value: bool) -> void:
    collection_enabled = value


func get_interaction_prompt() -> String:
    return "[E] Recolher pendrive"


func can_interact() -> bool:
    return (
        collection_enabled
        and not collected_item
        and is_instance_valid(inventory)
        and not inventory.has_mission_item(ITEM_ID)
    )


func interact() -> void:
    if not can_interact():
        return

    collected_item = true

    if not inventory.store_mission_item(ITEM_ID):
        collected_item = false
        return

    collected.emit(ITEM_ID)

    print("[MissionItems] USB drive collected.")

    queue_free()

# Aerovex collectible brackets registration V1
@onready var _aerovex_collectible_brackets_setup: bool = _queue_aerovex_collectible_brackets()

func _queue_aerovex_collectible_brackets() -> bool:
    call_deferred("_install_aerovex_collectible_brackets")
    return true

func _install_aerovex_collectible_brackets() -> void:
    var target := self as Node3D
    if not is_instance_valid(target) or not target.is_inside_tree() or target.is_queued_for_deletion():
        return
    if target.has_node("CollectibleBrackets") or target.has_node("CollectibleDiamond"):
        return
    var marker := preload("res://scripts/ui/collectible_brackets.gd").new()
    marker.name = "CollectibleBrackets"
    target.add_child(marker)
    marker.configure(target)

