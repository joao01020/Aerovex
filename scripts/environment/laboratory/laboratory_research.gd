extends Node3D

const Layout = preload(
    "res://scripts/environment/laboratory/laboratory_layout.gd"
)

var batches: Dictionary = {}
var materials: Dictionary = {}
var collision_body: StaticBody3D


func _ready() -> void:
    create_materials()

    collision_body = StaticBody3D.new()
    collision_body.name = "ResearchCollision"
    add_child(collision_body)

    for row in range(2):
        for index in range(2):
            create_workbench(
                Vector3(
                    5.5 + float(row) * 4.0,
                    Layout.UNDERGROUND_HEIGHT,
                    -9.0 + float(index) * 5.0
                )
            )

    create_cabinet(Vector3(
        10.8, Layout.UNDERGROUND_HEIGHT, -10.8
    ))

    create_cabinet(Vector3(
        7.8, Layout.UNDERGROUND_HEIGHT, -10.8
    ))

    create_batches()

    print("[LaboratoryResearch] Workbenches: 4")
    print("[LaboratoryResearch] Cabinets: 2")
    print("[LaboratoryResearch] Material batches: ",
        batches.size())
    print("[LaboratoryResearch] Collision shapes: ",
        collision_body.get_child_count())


func create_materials() -> void:
    materials["metal"] = create_material("#59636c")
    materials["dark"] = create_material("#252b30")
    materials["surface"] = create_material("#a2a7a8")
    materials["circuit"] = create_material("#28583c")
    materials["screen"] = create_material("#326b80", true)
    materials["indicator"] = create_material("#46d98a", true)


func create_material(
    color: String,
    emissive: bool = false
) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(color)
    material.roughness = 0.8

    if emissive:
        material.emission_enabled = true
        material.emission = Color(color)
        material.emission_energy_multiplier = 0.8

    return material


func add_instance(
    group: String,
    center: Vector3,
    size: Vector3
) -> void:
    if not batches.has(group):
        batches[group] = []

    batches[group].append(
        Transform3D(
            Basis.IDENTITY.scaled(size),
            center
        )
    )


func add_collision(
    center: Vector3,
    size: Vector3
) -> void:
    var shape := BoxShape3D.new()
    shape.size = size

    var collider := CollisionShape3D.new()
    collider.shape = shape

    collision_body.add_child(collider)
    collider.position = center


func create_workbench(base: Vector3) -> void:
    # Table surface.
    add_instance(
        "surface",
        base + Vector3(0, 0.95, 0),
        Vector3(2.4, 0.10, 0.9)
    )

    # Metal legs.
    for x in [-1.05, 1.05]:
        for z in [-0.35, 0.35]:
            add_instance(
                "metal",
                base + Vector3(x, 0.45, z),
                Vector3(0.08, 0.9, 0.08)
            )

    # Lower shelf.
    add_instance(
        "metal",
        base + Vector3(0, 0.25, 0),
        Vector3(2.2, 0.05, 0.7)
    )

    # Computer monitor.
    add_instance(
        "dark",
        base + Vector3(-0.65, 1.48, -0.22),
        Vector3(0.65, 0.40, 0.08)
    )

    add_instance(
        "screen",
        base + Vector3(-0.65, 1.48, -0.175),
        Vector3(0.57, 0.32, 0.01)
    )

    add_instance(
        "metal",
        base + Vector3(-0.65, 1.15, -0.22),
        Vector3(0.07, 0.30, 0.07)
    )

    # Keyboard.
    add_instance(
        "dark",
        base + Vector3(-0.65, 1.02, 0.18),
        Vector3(0.48, 0.035, 0.18)
    )

    # Oscilloscope.
    add_instance(
        "metal",
        base + Vector3(0.65, 1.18, -0.20),
        Vector3(0.65, 0.36, 0.35)
    )

    add_instance(
        "dark",
        base + Vector3(0.55, 1.20, -0.018),
        Vector3(0.35, 0.22, 0.015)
    )

    add_instance(
        "screen",
        base + Vector3(0.55, 1.20, -0.005),
        Vector3(0.30, 0.17, 0.008)
    )

    # Instrument controls.
    for i in range(3):
        add_instance(
            "dark",
            base + Vector3(
                0.88,
                1.08 + float(i) * 0.09,
                0.0
            ),
            Vector3(0.055, 0.055, 0.04)
        )

    # Circuit board.
    add_instance(
        "circuit",
        base + Vector3(0.55, 1.015, 0.24),
        Vector3(0.32, 0.025, 0.22)
    )

    # Electronic components.
    for i in range(4):
        add_instance(
            "dark",
            base + Vector3(
                0.44 + float(i) * 0.07,
                1.045,
                0.24
            ),
            Vector3(0.045, 0.035, 0.07)
        )

    add_instance(
        "indicator",
        base + Vector3(0.65, 1.04, 0.31),
        Vector3(0.025, 0.025, 0.025)
    )

    # Simplified workbench collision.
    add_collision(
        base + Vector3(0, 0.5, 0),
        Vector3(2.4, 1.0, 0.9)
    )

    # Equipment collision.
    add_collision(
        base + Vector3(0, 1.35, -0.22),
        Vector3(2.0, 0.7, 0.4)
    )


func create_cabinet(base: Vector3) -> void:
    add_instance(
        "metal",
        base + Vector3(0, 1.0, 0),
        Vector3(1.2, 2.0, 0.6)
    )

    for side in [-1.0, 1.0]:
        add_instance(
            "dark",
            base + Vector3(side * 0.30, 1.0, 0.31),
            Vector3(0.56, 1.85, 0.025)
        )

        add_instance(
            "metal",
            base + Vector3(side * 0.08, 1.0, 0.34),
            Vector3(0.035, 0.20, 0.04)
        )

    add_collision(
        base + Vector3(0, 1.0, 0),
        Vector3(1.2, 2.0, 0.6)
    )


func create_batches() -> void:
    for group in batches:
        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE
        mesh.material = materials[group]

        var multimesh := MultiMesh.new()
        multimesh.transform_format = MultiMesh.TRANSFORM_3D
        multimesh.mesh = mesh
        multimesh.instance_count = batches[group].size()

        for i in range(multimesh.instance_count):
            multimesh.set_instance_transform(
                i,
                batches[group][i]
            )

        var instance := MultiMeshInstance3D.new()
        instance.name = "ResearchBatch_" + str(group)
        instance.multimesh = multimesh
        instance.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        add_child(instance)
