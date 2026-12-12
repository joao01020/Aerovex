extends Node3D

const ABANDONED_SUV := preload(
    "res://assets/models/vehicles/rusty_abandoned_suv/rusty-abandoned-suv.glb"
)

const SUV_SCALE := 2.5
const SUV_POSITION := Vector3(50.56331, 0.0, 17.40779)


func _ready() -> void:
    create_abandoned_suv()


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
