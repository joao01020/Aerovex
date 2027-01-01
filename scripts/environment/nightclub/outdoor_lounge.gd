extends Node3D

@export var area_size := Vector2(10.0, 8.0)

var batches: Dictionary = {}
var materials: Dictionary = {}
var collision_body: StaticBody3D


func _ready() -> void:
    area_size.x = maxf(area_size.x, 7.0)
    area_size.y = maxf(area_size.y, 6.0)

    create_materials()

    collision_body = StaticBody3D.new()
    collision_body.name = "LoungeCollision"
    add_child(collision_body)

    create_bar()
    create_tables()
    create_bar_clutter()
    create_lighting()
    create_batches()

    set_process(false)
    set_physics_process(false)

    print("[Nightclub] Outdoor lounge initialized.")


func create_materials() -> void:
    materials["Metal"] = make_material(
        Color("#24262c"), 0.65
    )

    materials["Wood"] = make_material(
        Color("#594333"), 0.85
    )

    materials["Counter"] = make_material(
        Color("#302a27"), 0.45
    )

    materials["BlueLED"] = make_material(
        Color("#346aff"), 0.5, true
    )

    materials["PurpleLED"] = make_material(
        Color("#a338ff"), 0.5, true
    )

    materials["WarmLED"] = make_material(
        Color("#ffd2a0"), 0.5, true
    )


func make_material(
    color: Color,
    roughness: float,
    emissive: bool = false
) -> StandardMaterial3D:

    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness

    if emissive:
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        material.emission_enabled = true
        material.emission = color
        material.emission_energy_multiplier = 1.3

    return material


func create_bar() -> void:
    var bar_width := minf(5.6, area_size.x - 1.0)
    var z := area_size.y * 0.5 - 0.75

    add_box(
        Vector3(0, 0.55, z),
        Vector3(bar_width, 1.10, 0.90),
        "Metal",
        true
    )

    add_box(
        Vector3(0, 1.13, z - 0.05),
        Vector3(bar_width + 0.15, 0.10, 1.05),
        "Counter"
    )

    # Wooden decorative facade.

    for i in range(12):
        var x := (
            float(i) / 11.0 - 0.5
        ) * (bar_width - 0.20)

        add_box(
            Vector3(x, 0.55, z - 0.465),
            Vector3(0.30, 0.90, 0.035),
            "Wood"
        )

    # Decorative lighting.

    add_box(
        Vector3(0, 0.99, z - 0.49),
        Vector3(bar_width, 0.025, 0.025),
        "PurpleLED"
    )

    add_box(
        Vector3(0, 0.09, z - 0.49),
        Vector3(bar_width, 0.025, 0.025),
        "BlueLED"
    )

    # Shelving.

    for y in [1.50, 1.95]:
        add_box(
            Vector3(0, y, z + 0.34),
            Vector3(bar_width, 0.06, 0.23),
            "Wood"
        )

    for side in [-1.0, 1.0]:
        add_box(
            Vector3(side * (bar_width * 0.5 - 0.08), 1.48, z + 0.36),
            Vector3(0.07, 0.92, 0.10),
            "Metal"
        )


func create_tables() -> void:
    for side in [-1.0, 1.0]:
        for row in range(2):
            var position := Vector3(
                side * area_size.x * 0.24,
                0,
                -area_size.y * 0.24 + float(row) * 1.65
            )

            create_table(position)

            # PATIO_UMBRELLAS_V1
            if (side == -1.0 and row == 0) or (side == 1.0 and row == 1):
                preload("res://scripts/environment/props/patio_umbrella.gd").create(
                    self,
                    position,
                    float(side) * 0.22
                )

            for stool_side in [-1.0, 1.0]:
                var stool_position := position + Vector3(stool_side * 0.73, 0, 0)
                create_stool(stool_position)

                if side == -1.0 and row == 0 and stool_side == -1.0:
                    var marker := Marker3D.new()
                    marker.name = "LucasSeat"
                    marker.position = stool_position
                    marker.rotation.y = atan2(
                        position.x - stool_position.x,
                        position.z - stool_position.z
                    )
                    add_child(marker)


func create_table(position: Vector3) -> void:
    add_cylinder(
        position + Vector3(0, 1.05, 0),
        Vector3(0.88, 0.07, 0.88),
        "Wood"
    )

    add_cylinder(
        position + Vector3(0, 0.54, 0),
        Vector3(0.10, 1.04, 0.10),
        "Metal"
    )

    add_cylinder(
        position + Vector3(0, 0.04, 0),
        Vector3(0.56, 0.08, 0.56),
        "Metal"
    )

    add_cylinder_collision(
        position + Vector3(0, 0.55, 0),
        0.44,
        1.10
    )


func create_stool(position: Vector3) -> void:
    add_cylinder(
        position + Vector3(0, 0.70, 0),
        Vector3(0.37, 0.07, 0.37),
        "Wood"
    )

    add_cylinder(
        position + Vector3(0, 0.36, 0),
        Vector3(0.07, 0.68, 0.07),
        "Metal"
    )

    add_cylinder(
        position + Vector3(0, 0.035, 0),
        Vector3(0.31, 0.07, 0.31),
        "Metal"
    )

    add_cylinder_collision(
        position + Vector3(0, 0.37, 0),
        0.185,
        0.74
    )


func create_lighting() -> void:
    for side in [-1.0, 1.0]:
        var x: float = float(side) * (area_size.x * 0.5 - 0.20)

        add_box(
            Vector3(x, 1.45, area_size.y * 0.5 - 0.2),
            Vector3(0.10, 2.90, 0.10),
            "Metal",
            true
        )

        add_box(
            Vector3(x, 2.80, area_size.y * 0.5 - 0.2),
            Vector3(0.20, 0.08, 0.20),
            "WarmLED"
        )

        var light := OmniLight3D.new()

        light.position = Vector3(
            side * area_size.x * 0.28,
            2.60,
            area_size.y * 0.5 - 1.2
        )

        light.light_color = (
            Color("#675bff")
            if side < 0.0
            else Color("#c45bff")
        )

        light.light_energy = 0.65
        light.omni_range = 5.0
        light.shadow_enabled = false

        add_child(light)


func add_box(
    location: Vector3,
    dimensions: Vector3,
    material_name: String,
    collision: bool = false
) -> void:

    register_part(
        "Box", material_name, location, dimensions
    )

    if collision:
        var shape := BoxShape3D.new()
        shape.size = dimensions

        var collider := CollisionShape3D.new()
        collider.shape = shape
        collider.position = location

        collision_body.add_child(collider)


func add_cylinder(
    location: Vector3,
    dimensions: Vector3,
    material_name: String
) -> void:

    register_part(
        "Cylinder", material_name, location, dimensions
    )


func add_cylinder_collision(
    location: Vector3,
    radius: float,
    height: float
) -> void:

    var shape := CylinderShape3D.new()
    shape.radius = radius
    shape.height = height

    var collider := CollisionShape3D.new()
    collider.shape = shape
    collider.position = location

    collision_body.add_child(collider)


func register_part(
    kind: String,
    material_name: String,
    location: Vector3,
    dimensions: Vector3
) -> void:

    var key := kind + "_" + material_name

    if not batches.has(key):
        batches[key] = {
            "kind": kind,
            "material": material_name,
            "transforms": []
        }

    batches[key]["transforms"].append(
        Transform3D(
            Basis.IDENTITY.scaled(dimensions),
            location
        )
    )


func create_batches() -> void:
    var total := 0

    for key in batches:
        var data: Dictionary = batches[key]
        var mesh: PrimitiveMesh

        if data["kind"] == "Cylinder":
            var cylinder := CylinderMesh.new()
            cylinder.top_radius = 0.5
            cylinder.bottom_radius = 0.5
            cylinder.height = 1.0
            cylinder.radial_segments = 12
            cylinder.rings = 0
            mesh = cylinder
        else:
            var cube := BoxMesh.new()
            cube.size = Vector3.ONE
            mesh = cube

        mesh.material = materials[data["material"]]

        var transforms: Array = data["transforms"]

        var multimesh := MultiMesh.new()
        multimesh.transform_format = MultiMesh.TRANSFORM_3D
        multimesh.mesh = mesh
        multimesh.instance_count = transforms.size()

        for i in range(transforms.size()):
            multimesh.set_instance_transform(i, transforms[i])

        var visual := MultiMeshInstance3D.new()
        visual.name = "NightclubBatch_" + str(key)
        visual.multimesh = multimesh
        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        add_child(visual)

        total += transforms.size()

    print(
        "[Nightclub] Components: ", total,
        " | Batches: ", batches.size(),
        " | Dynamic lights: 2"
    )

    batches.clear()


# BAR_CLUTTER_V1
func create_bar_clutter() -> void:
    var clutter := preload(
        "res://scripts/environment/props/bar_clutter.gd"
    ).new()

    var table_y := 1.085

    for side in [-1.0, 1.0]:
        for row in range(2):
            var center := Vector3(
                float(side) * area_size.x * 0.24,
                table_y,
                -area_size.y * 0.24 + float(row) * 1.65
            )

            if not (side == 1.0 and row == 0):
                clutter.ashtray(
                    center + Vector3(0.19, 0, -0.13),
                    float(side) + float(row)
                )

                clutter.bottle(
                    center + Vector3(-0.16, 0, 0.14),
                    float(row) * 1.7,
                    false,
                    side > 0.0
                )

    var bar_z := area_size.y * 0.5 - 0.75

    clutter.ashtray(
        Vector3(-1.65, 1.18, bar_z - 0.20),
        0.8
    )

    clutter.bottle(
        Vector3(-1.95, 1.18, bar_z - 0.10),
        1.2,
        false,
        true
    )

    clutter.bottle(
        Vector3(1.85, 1.18, bar_z - 0.15),
        2.1
    )

    # Discarded bottles near the counter.
    clutter.bottle(
        Vector3(-2.55, 0.0, bar_z - 0.72),
        0.75,
        true
    )

    clutter.bottle(
        Vector3(2.45, 0.0, bar_z - 0.85),
        2.4,
        true,
        true
    )

    clutter.bottle(
        Vector3(2.70, 0.0, bar_z - 0.70),
        1.1
    )

    clutter.flush(self, "VielaOutdoorClutter")
