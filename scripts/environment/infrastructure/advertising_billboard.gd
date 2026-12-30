extends Node3D

var metal: StandardMaterial3D


func _ready() -> void:
    metal = StandardMaterial3D.new()
    metal.albedo_color = Color("#292d32")
    metal.metallic = 0.55
    metal.roughness = 0.65

    for x in [-2.8, 2.8]:
        create_box(
            Vector3(x, 1.65, 0),
            Vector3(0.30, 3.30, 0.35),
            metal, true
        )

        create_box(
            Vector3(x, 0.12, 0),
            Vector3(0.65, 0.24, 0.65),
            metal, true
        )

    create_box(
        Vector3(0, 4.35, 0),
        Vector3(8.0, 3.5, 0.32),
        metal, true
    )

    var animation := preload(
        "res://scripts/environment/infrastructure/billboard_animation.gd"
    ).new()

    animation.name = "BillboardAnimation"
    add_child(animation)

    print("[Billboard] Animated display initialized.")


func create_box(
    position_value: Vector3,
    size_value: Vector3,
    material: StandardMaterial3D,
    collision: bool = false
) -> void:
    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()

    mesh.size = size_value
    mesh.material = material
    visual.mesh = mesh
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    add_child(visual)
    visual.position = position_value

    if collision:
        var body := StaticBody3D.new()
        var collider := CollisionShape3D.new()
        var shape := BoxShape3D.new()

        shape.size = size_value
        collider.shape = shape

        add_child(body)
        body.position = position_value
        body.add_child(collider)
