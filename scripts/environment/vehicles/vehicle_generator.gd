extends Node3D

const ABANDONED_SUV := preload(
    "res://assets/models/vehicles/rusty_abandoned_suv/rusty-abandoned-suv.glb"
)

const PARKED_SEDAN := preload(
    "res://assets/models/vehicles/bronze_sedan/bronze-sedan-car.glb"
)

const SEDAN_SCALE := 2.4
const SEDAN_POSITION := Vector3(68.0, 0.0, 0.5)

const SUV_SCALE := 2.5
const SUV_POSITION := Vector3(50.56331, 0.0, 17.40779)


func _ready() -> void:
    create_abandoned_suv()
    create_parked_sedan()


func create_abandoned_suv() -> void:
    var vehicle := StaticBody3D.new()
    vehicle.name = "AbandonedSUV01"
    vehicle.position = SUV_POSITION
    vehicle.rotation.y = deg_to_rad(27.0)
    add_child(vehicle)

    var model := ABANDONED_SUV.instantiate() as Node3D
    model.scale = Vector3.ONE * SUV_SCALE
    model.position.y = 0.397599 * SUV_SCALE
    vehicle.add_child(model)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = Vector3(2.20, 1.98, 4.73)
    collision.shape = shape
    collision.position.y = shape.size.y * 0.5

    vehicle.add_child(collision)

    print("[Vehicles] AbandonedSUV01 spawned at ", vehicle.position)


func create_parked_sedan() -> void:
    var vehicle := StaticBody3D.new()
    vehicle.name = "ParkedSedan01"
    vehicle.position = SEDAN_POSITION
    vehicle.rotation.y = deg_to_rad(90.0)
    add_child(vehicle)

    var model := PARKED_SEDAN.instantiate() as Node3D
    model.scale = Vector3.ONE * SEDAN_SCALE
    model.position.y = 0.302527 * SEDAN_SCALE
    vehicle.add_child(model)

    adjust_sedan_material(model)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = Vector3(
        0.82564,
        0.604899,
        1.89761
    ) * SEDAN_SCALE

    collision.shape = shape
    collision.position.y = shape.size.y * 0.5

    vehicle.add_child(collision)

    print("[Vehicles] ParkedSedan01 spawned at ", vehicle.position)


func adjust_sedan_material(node: Node) -> void:
    if node is MeshInstance3D:
        var visual := node as MeshInstance3D

        if visual.mesh != null:
            for i in range(visual.mesh.get_surface_count()):
                var original := visual.get_active_material(i)

                if original is StandardMaterial3D:
                    var material := original.duplicate() as StandardMaterial3D

                    material.metallic = 0.35
                    material.roughness = 0.65

                    visual.set_surface_override_material(i, material)

    for child in node.get_children():
        adjust_sedan_material(child)
