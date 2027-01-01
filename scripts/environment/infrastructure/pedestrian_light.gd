extends Node3D

static var shared_materials: Dictionary = {}

var red_parts: Array[MeshInstance3D] = []
var green_parts: Array[MeshInstance3D] = []


func _ready() -> void:
    initialize_materials()
    create_structure()

    if "--disable-signal-batching" not in OS.get_cmdline_user_args():
        optimize_geometry()

    set_signal(false, true)


func initialize_materials() -> void:
    if not shared_materials.is_empty():
        return

    shared_materials["metal"] = preload(
        "res://assets/materials/environment/streetlight_metal.tres"
    )

    var housing := StandardMaterial3D.new()
    housing.albedo_color = Color("#191c20")
    housing.roughness = 0.85
    shared_materials["housing"] = housing

    var inactive := StandardMaterial3D.new()
    inactive.albedo_color = Color("#25292b")
    shared_materials["off"] = inactive

    for key in ["red", "green"]:
        var color := Color("#ff3025") if key == "red" else Color("#25e66b")

        var material := StandardMaterial3D.new()
        material.albedo_color = color
        material.emission_enabled = true
        material.emission = color
        material.emission_energy_multiplier = 2.0

        shared_materials[key] = material


func create_structure() -> void:
    part(
        Vector3(0, 1.20, 0),
        Vector3(0.10, 3.0, 0.10),
        "metal"
    )

    part(
        Vector3(0, 2.55, 0.09),
        Vector3(0.32, 0.65, 0.18),
        "housing"
    )

    for y in [2.71, 2.39]:
        part(
            Vector3(0, y + 0.14, 0.22),
            Vector3(0.31, 0.04, 0.20),
            "housing"
        )

    create_person(2.71, false, red_parts)
    create_person(2.39, true, green_parts)

    var body := StaticBody3D.new()
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = Vector3(0.10, 3.0, 0.10)
    collider.shape = shape
    collider.position.y = 1.20

    add_child(body)
    body.add_child(collider)

    # INFRASTRUCTURE_COLLISION_V2
    add_structure_collision(
        body,
        Vector3(0, 2.55, 0.12),
        Vector3(0.32, 0.65, 0.24)
    )


func create_person(
    y: float,
    walking: bool,
    parts: Array[MeshInstance3D]
) -> void:
    parts.append(part(
        Vector3(0, y + 0.095, 0.19),
        Vector3(0.048, 0.048, 0.018),
        "off"
    ))

    parts.append(part(
        Vector3(0, y + 0.015, 0.19),
        Vector3(0.055, 0.10, 0.018),
        "off"
    ))

    for side in [-1.0, 1.0]:
        var arm := part(
            Vector3(side * 0.055, y + 0.015, 0.19),
            Vector3(0.025, 0.085, 0.018),
            "off"
        )

        var leg := part(
            Vector3(side * 0.028, y - 0.085, 0.19),
            Vector3(0.028, 0.10, 0.018),
            "off"
        )

        if walking:
            arm.rotation_degrees.z = side * 35.0
            leg.rotation_degrees.z = side * 28.0
            leg.position.x = side * 0.045

        parts.append(arm)
        parts.append(leg)


func set_signal(
    walk: bool,
    red_visible: bool = true
) -> void:
    for visual in red_parts:
        visual.material_override = shared_materials[
            "red" if not walk and red_visible else "off"
        ]

    for visual in green_parts:
        visual.material_override = shared_materials[
            "green" if walk else "off"
        ]


func part(
    location: Vector3,
    dimensions: Vector3,
    material_key: String
) -> MeshInstance3D:
    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()

    mesh.size = dimensions
    visual.mesh = mesh
    visual.position = location
    visual.material_override = shared_materials[material_key]

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)

    return visual


func optimize_geometry() -> void:
    var housing_parts: Array[MeshInstance3D] = []

    for child in get_children():
        if child is MeshInstance3D:
            if child.material_override == shared_materials["housing"]:
                housing_parts.append(child)

    merge_parts(housing_parts, "Housing")
    merge_parts(red_parts, "RedSignal")
    merge_parts(green_parts, "GreenSignal")

    # PEDESTRIAN_REGIONAL_BATCH_V1
    # Register only fixed structural geometry.
    for child in get_children():
        if not child is MeshInstance3D:
            continue

        if child.material_override == shared_materials["metal"]:
            child.set_meta("traffic_static_batch", true)

        elif child.material_override == shared_materials["housing"]:
            child.set_meta("traffic_static_batch", true)


func merge_parts(
    parts: Array[MeshInstance3D],
    visual_name: String
) -> void:
    if parts.size() <= 1:
        return

    var material := parts[0].material_override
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
        return

    var merged := MeshInstance3D.new()
    merged.name = visual_name
    merged.mesh = merged_mesh
    merged.material_override = material
    merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    add_child(merged)

    for visual in parts:
        remove_child(visual)
        visual.queue_free()

    parts.clear()
    parts.append(merged)


func add_structure_collision(
    body: StaticBody3D,
    center: Vector3,
    dimensions: Vector3,
    orientation: Basis = Basis.IDENTITY
) -> void:
    var shape := BoxShape3D.new()
    shape.size = dimensions

    var collider := CollisionShape3D.new()
    collider.shape = shape
    collider.transform = Transform3D(
        orientation,
        center
    )

    body.add_child(collider)
