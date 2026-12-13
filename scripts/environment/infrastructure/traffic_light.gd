extends Node3D

static var shared_materials: Dictionary = {}

var lenses: Array[MeshInstance3D] = []

const COLORS := [
    Color("#ff3025"),
    Color("#ffc329"),
    Color("#25e66b")
]


func _ready() -> void:
    initialize_materials()
    create_structure()

    if "--disable-signal-batching" not in OS.get_cmdline_user_args():
        optimize_geometry()

    set_signal(0)


func initialize_materials() -> void:
    if not shared_materials.is_empty():
        return

    shared_materials["metal"] = preload(
        "res://assets/materials/environment/streetlight_metal.tres"
    )

    var housing := StandardMaterial3D.new()
    housing.albedo_color = Color("#202327")
    housing.roughness = 0.85
    shared_materials["housing"] = housing

    for i in range(3):
        var inactive := StandardMaterial3D.new()
        inactive.albedo_color = COLORS[i].darkened(0.85)
        inactive.roughness = 0.45

        var active := StandardMaterial3D.new()
        active.albedo_color = COLORS[i]
        active.emission_enabled = true
        active.emission = COLORS[i]
        active.emission_energy_multiplier = 2.5

        shared_materials["off_%d" % i] = inactive
        shared_materials["on_%d" % i] = active


func create_structure() -> void:
    part(
        Vector3(0, 2.5, 0),
        Vector3(0.16, 5.0, 0.16),
        "metal"
    )

    part(
        Vector3(0, 0.15, 0),
        Vector3(0.30, 0.30, 0.30),
        "metal"
    )

    part(
        Vector3(-1.7, 4.92, 0),
        Vector3(3.4, 0.13, 0.13),
        "metal"
    )

    part(
        Vector3(-3.25, 4.38, 0),
        Vector3(0.42, 1.08, 0.28),
        "housing"
    )

    for i in range(3):
        var y := 4.72 - float(i) * 0.34

        var lens := MeshInstance3D.new()
        var mesh := CylinderMesh.new()

        mesh.top_radius = 0.135
        mesh.bottom_radius = 0.135
        mesh.height = 0.045
        mesh.radial_segments = 16

        lens.mesh = mesh
        lens.rotation_degrees.x = 90.0
        lens.position = Vector3(-3.25, y, 0.16)
        lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

        add_child(lens)
        lenses.append(lens)

        part(
            Vector3(-3.25, y + 0.15, 0.23),
            Vector3(0.32, 0.045, 0.25),
            "housing"
        )

    var body := StaticBody3D.new()
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = Vector3(0.16, 5.0, 0.16)
    collider.shape = shape
    collider.position.y = 2.5

    add_child(body)
    body.add_child(collider)


func set_signal(state: int) -> void:
    for i in range(lenses.size()):
        var key := "on_%d" % i if i == state else "off_%d" % i
        lenses[i].material_override = shared_materials[key]


func part(
    location: Vector3,
    dimensions: Vector3,
    material_key: String
) -> void:
    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()

    mesh.size = dimensions
    visual.mesh = mesh
    visual.position = location
    visual.material_override = shared_materials[material_key]
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    add_child(visual)


func optimize_geometry() -> void:
    for key in ["metal", "housing"]:
        var parts: Array[MeshInstance3D] = []
        var material: Material = shared_materials[key]

        for child in get_children():
            if child is MeshInstance3D:
                if child.material_override == material:
                    parts.append(child)

        if parts.size() <= 1:
            continue

        var tool := SurfaceTool.new()
        tool.begin(Mesh.PRIMITIVE_TRIANGLES)

        for visual in parts:
            tool.append_from(
                visual.mesh,
                0,
                visual.transform
            )

        var merged_mesh := tool.commit()

        if merged_mesh == null:
            continue

        var merged := MeshInstance3D.new()
        merged.name = key.capitalize()
        merged.mesh = merged_mesh
        merged.material_override = material
        merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

        add_child(merged)

        for visual in parts:
            remove_child(visual)
            visual.queue_free()
