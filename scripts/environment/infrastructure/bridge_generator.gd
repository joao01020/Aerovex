extends RefCounted

const RiverLayout = preload(
    "res://scripts/environment/infrastructure/river_layout.gd"
)

var root: Node3D

var concrete: Material = preload(
    "res://assets/materials/environment/building_concrete.tres"
)

var asphalt: Material = preload(
    "res://assets/materials/environment/asphalt.tres"
)

var metal: Material = preload(
    "res://assets/materials/environment/streetlight_metal.tres"
)

var marking_material := StandardMaterial3D.new()

var rail_transforms: Array[Transform3D] = []


func generate(city: Node3D) -> void:
    root = Node3D.new()
    root.name = "RiverBridge"

    city.add_child(root)

    root.position = Vector3(
        RiverLayout.CENTER_X,
        0.0,
        RiverLayout.CROSSING_Z
    )

    marking_material.albedo_color = Color("#c4b675")
    marking_material.roughness = 1.0

    create_deck()
    create_supports()
    create_approaches()
    create_guardrails()
    create_rail_batch()

    print("[Bridge] Concrete bridge generated")
    print("[Bridge] Length: 32 meters")
    print("[Bridge] River channel remains dry")


func create_deck() -> void:
    add_box(
        Vector3(0, -0.6, 0),
        Vector3(32.0, 1.2, 10.0),
        concrete,
        true
    )

    add_box(
        Vector3(0, 0.025, 0),
        Vector3(32.0, 0.05, 8.0),
        asphalt
    )

    for side in [-1.0, 1.0]:
        add_box(
            Vector3(0, 0.12, side * 4.5),
            Vector3(32.0, 0.24, 1.0),
            concrete,
            true
        )

    for i in range(6):
        add_box(
            Vector3(-13.5 + i * 5.4, 0.055, 0),
            Vector3(2.6, 0.006, 0.15),
            marking_material
        )


func create_supports() -> void:
    for x in [-6.0, 6.0]:
        for z in [-3.0, 3.0]:
            add_box(
                Vector3(x, -2.9, z),
                Vector3(1.4, 4.6, 1.6),
                concrete,
                true
            )

        add_box(
            Vector3(x, -1.45, 0),
            Vector3(1.8, 0.7, 9.4),
            concrete,
            true
        )

    for x in [-15.0, 15.0]:
        add_box(
            Vector3(x, -2.6, 0),
            Vector3(2.0, 4.0, 10.0),
            concrete,
            true
        )


func create_approaches() -> void:
    for x in [-23.0, 24.0]:
        var length := 14.0 if x < 0.0 else 16.0

        add_box(
            Vector3(x, 0.025, 0),
            Vector3(length, 0.05, 8.0),
            asphalt,
            true
        )

        for side in [-1.0, 1.0]:
            add_box(
                Vector3(x, 0.12, side * 4.5),
                Vector3(length, 0.24, 1.0),
                concrete,
                true
            )


func create_guardrails() -> void:
    for side in [-1.0, 1.0]:
        var z: float = side * 4.85

        for i in range(17):
            add_rail(
                Vector3(-16.0 + i * 2.0, 0.72, z),
                Vector3(0.09, 0.96, 0.09)
            )

        for y in [0.58, 1.18]:
            add_rail(
                Vector3(0, y, z),
                Vector3(32.0, 0.09, 0.09)
            )

        add_collision(
            Vector3(0, 0.72, z),
            Vector3(32.0, 0.96, 0.12)
        )


func add_rail(
    position: Vector3,
    size: Vector3
) -> void:
    rail_transforms.append(
        Transform3D(
            Basis.IDENTITY.scaled(size),
            position
        )
    )


func create_rail_batch() -> void:
    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = metal

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = mesh
    batch.instance_count = rail_transforms.size()

    for i in range(rail_transforms.size()):
        batch.set_instance_transform(
            i,
            rail_transforms[i]
        )

    var visual := MultiMeshInstance3D.new()
    visual.name = "BridgeGuardrails"
    visual.multimesh = batch
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(visual)


func add_box(
    position: Vector3,
    size: Vector3,
    material: Material,
    collision: bool = false
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh.material = material

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.position = position
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(visual)

    if collision:
        add_collision(position, size)


func add_collision(
    position: Vector3,
    size: Vector3
) -> void:
    var body := StaticBody3D.new()
    body.position = position

    var shape := BoxShape3D.new()
    shape.size = size

    var collider := CollisionShape3D.new()
    collider.shape = shape

    body.add_child(collider)
    root.add_child(body)
