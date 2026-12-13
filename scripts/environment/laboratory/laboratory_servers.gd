extends Node3D

const Layout = preload(
    "res://scripts/environment/laboratory/laboratory_layout.gd"
)

const RACK_HEIGHT := 2.2
const RACK_WIDTH := 0.8
const RACK_DEPTH := 1.0

var batches: Dictionary = {}
var materials: Dictionary = {}
var collision_body: StaticBody3D


func _ready() -> void:
    create_materials()

    collision_body = StaticBody3D.new()
    collision_body.name = "ServerCollision"
    add_child(collision_body)

    for row in range(2):
        for index in range(4):
            var center := Vector3(
                -10.9 + float(row) * 3.7,
                Layout.UNDERGROUND_HEIGHT,
                -10.0 + float(index) * 2.0
            )

            create_rack(center, row == 0)

    create_batches()

    print("[LaboratoryServers] Racks: 8")
    print("[LaboratoryServers] Material batches: ",
        batches.size())

    print("[LaboratoryServers] Collision shapes: ",
        collision_body.get_child_count())


func create_materials() -> void:
    materials["cabinet"] = create_material("#292f35")
    materials["panel"] = create_material("#151a20")
    materials["metal"] = create_material("#69747c")
    materials["green"] = create_material("#36d978", true)
    materials["blue"] = create_material("#428dff", true)


func create_material(
    color: String,
    emissive: bool = false
) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()

    material.albedo_color = Color(color)
    material.roughness = 0.75

    if emissive:
        material.emission_enabled = true
        material.emission = Color(color)
        material.emission_energy_multiplier = 1.5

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


func create_rack(base: Vector3, face_right: bool) -> void:
    var front := 1.0 if face_right else -1.0

    # Cabinet.
    add_instance(
        "cabinet",
        base + Vector3(0, RACK_HEIGHT * 0.5, 0),
        Vector3(RACK_DEPTH, RACK_HEIGHT, RACK_WIDTH)
    )

    # Front panel.
    add_instance(
        "panel",
        base + Vector3(front * 0.51, 1.1, 0),
        Vector3(0.02, 2.0, 0.68)
    )

    # Server units.
    for unit in range(8):
        var y := 0.25 + float(unit) * 0.23

        add_instance(
            "metal",
            base + Vector3(front * 0.53, y, 0),
            Vector3(0.025, 0.15, 0.60)
        )

        add_instance(
            "panel",
            base + Vector3(front * 0.55, y, 0.06),
            Vector3(0.012, 0.07, 0.36)
        )

        add_instance(
            "green",
            base + Vector3(front * 0.56, y, -0.23),
            Vector3(0.015, 0.025, 0.025)
        )

        add_instance(
            "blue" if unit % 3 == 0 else "green",
            base + Vector3(front * 0.56, y, -0.17),
            Vector3(0.015, 0.025, 0.025)
        )

    # One collision shape per cabinet.
    var shape := BoxShape3D.new()

    shape.size = Vector3(
        RACK_DEPTH,
        RACK_HEIGHT,
        RACK_WIDTH
    )

    var collider := CollisionShape3D.new()
    collider.shape = shape

    collision_body.add_child(collider)

    collider.position = (
        base + Vector3(0, RACK_HEIGHT * 0.5, 0)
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
        instance.name = "ServerBatch_" + str(group)
        instance.multimesh = multimesh

        instance.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        add_child(instance)

        print("[LaboratoryServers] ", group,
            ": ", multimesh.instance_count, " instances")
