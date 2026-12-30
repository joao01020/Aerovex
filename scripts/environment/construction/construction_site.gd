extends Node3D

@export var plot_size: Vector2 = Vector2(14.0, 14.0)

const FLOOR_COUNT: int = 3
const FLOOR_HEIGHT: float = 3.1
const STAIR_STEPS: int = 18
const STAIR_WIDTH: float = 1.25
const STAIR_RUN: float = 4.86

const CONCRETE = preload(
    "res://assets/materials/environment/concrete_worn.tres"
)

var groups: Dictionary = {}
var materials: Dictionary = {}

var collision_body: StaticBody3D

var work_lights: Array[SpotLight3D] = []
var site_lamps_on: bool = false
var site_atmosphere_bound: bool = false


func _ready() -> void:
    if plot_size.x < 7.5 or plot_size.y < 12.0:
        push_error("Construction site plot is too small.")
        return

    collision_body = StaticBody3D.new()
    collision_body.name = "ConstructionCollision"
    add_child(collision_body)

    create_materials()
    create_structure()
    create_stairs()
    create_scaffolding()
    create_fences()
    create_gate()
    create_supplies()
    create_admin_container()
    create_masonry()
    create_cement_mixer()
    create_container_details()
    create_work_lights()
    flush_batches()

    call_deferred("bind_site_lights")

    print("[ConstructionSite] Floors: ", FLOOR_COUNT)
    print("[ConstructionSite] Initialized")


func create_materials() -> void:
    materials["concrete"] = CONCRETE

    add_material("fence", Color("#354b5e"))
    add_material("steel", Color("#484c50"))
    add_material("brick", Color("#a4674d"))
    add_material("wood", Color("#95734e"))
    add_material("cement", Color("#c1b9a4"))


func add_material(key: String, color: Color) -> void:
    var material := StandardMaterial3D.new()

    material.albedo_color = color
    material.roughness = 0.9

    materials[key] = material


func create_structure() -> void:
    var width := minf(10.0, plot_size.x - 3.0)
    var depth := minf(8.0, plot_size.y - 4.0)
    var center_z: float = -0.7

    # Floor slabs.
    for level in range(FLOOR_COUNT + 1):
        var y := float(level) * FLOOR_HEIGHT + 0.12

        if level == 0:
            add_box(
                "concrete",
                Vector3(0, y, center_z),
                Vector3(width, 0.24, depth),
                true
            )
        else:
            create_open_slab(width, depth, center_z, y)

    # Columns and beams.
    for floor_index in range(FLOOR_COUNT):
        var base_y := float(floor_index) * FLOOR_HEIGHT

        for x_index in range(3):
            var x := lerpf(
                -width * 0.5 + 0.25,
                width * 0.5 - 0.25,
                float(x_index) / 2.0
            )

            for side in [-1.0, 1.0]:
                var z := center_z + float(side) * (
                    depth * 0.5 - 0.25
                )

                add_box(
                    "concrete",
                    Vector3(x, base_y + 1.55, z),
                    Vector3(0.45, FLOOR_HEIGHT, 0.45),
                    true
                )

            add_box(
                "concrete",
                Vector3(
                    x,
                    base_y + FLOOR_HEIGHT - 0.15,
                    center_z
                ),
                Vector3(0.30, 0.35, depth),
                true
            )

        for side in [-1.0, 1.0]:
            add_box(
                "concrete",
                Vector3(
                    0,
                    base_y + FLOOR_HEIGHT - 0.15,
                    center_z + float(side) * (depth * 0.5 - 0.25)
                ),
                Vector3(width, 0.35, 0.30),
                true
            )

    create_rebars(width, depth, center_z)


func create_rebars(
    width: float,
    depth: float,
    center_z: float
) -> void:
    var y := FLOOR_COUNT * FLOOR_HEIGHT + 0.6

    for side_x in [-1.0, 1.0]:
        for side_z in [-1.0, 1.0]:
            var x := float(side_x) * (width * 0.5 - 0.25)
            var z := center_z + float(side_z) * (depth * 0.5 - 0.25)

            for offset in [-0.12, 0.12]:
                add_box(
                    "steel",
                    Vector3(x + float(offset), y, z),
                    Vector3(0.025, 0.9, 0.025)
                )


func create_fences() -> void:
    var half_x := plot_size.x * 0.5 - 0.15
    var half_z := plot_size.y * 0.5 - 0.15

    var height: float = 2.2
    var gate_width: float = 3.2

    for side in [-1.0, 1.0]:
        add_box(
            "fence",
            Vector3(float(side) * half_x, height * 0.5, 0),
            Vector3(0.07, height, half_z * 2.0),
            true
        )

    add_box(
        "fence",
        Vector3(0, height * 0.5, -half_z),
        Vector3(half_x * 2.0, height, 0.07),
        true
    )

    var section_width := half_x - gate_width * 0.5

    for side in [-1.0, 1.0]:
        add_box(
            "fence",
            Vector3(
                float(side) * (
                    gate_width * 0.5 + section_width * 0.5
                ),
                height * 0.5,
                half_z
            ),
            Vector3(section_width, height, 0.07),
            true
        )

    for side in [-1.0, 1.0]:
        for index in range(8):
            var z := lerpf(
                -half_z,
                half_z,
                float(index) / 7.0
            )

            add_box(
                "steel",
                Vector3(float(side) * half_x, 1.15, z),
                Vector3(0.12, 2.3, 0.12)
            )


func create_gate() -> void:
    var front := plot_size.y * 0.5 - 0.15

    for side in [-1.0, 1.0]:
        var x := float(side) * 1.6

        add_box(
            "steel",
            Vector3(x, 1.25, front),
            Vector3(0.18, 2.5, 0.18),
            true
        )

        # Open gate leaves.
        add_box(
            "fence",
            Vector3(x, 1.1, front - 0.8),
            Vector3(0.08, 2.2, 1.6),
            true
        )


func create_supplies() -> void:
    var front := plot_size.y * 0.5 - 2.8
    var side_x := plot_size.x * 0.5 - 1.8

    # Stack of bricks.
    for layer in range(4):
        for row in range(3):
            for column in range(5):
                add_box(
                    "brick",
                    Vector3(
                        -side_x + float(column) * 0.26 - 0.52,
                        0.07 + float(layer) * 0.12,
                        front + float(row) * 0.15 - 0.15
                    ),
                    Vector3(0.24, 0.11, 0.13)
                )

    add_collision(
        Vector3(-side_x, 0.25, front),
        Vector3(1.3, 0.5, 0.45)
    )

    # Stacked wooden boards.
    for layer in range(6):
        add_box(
            "wood",
            Vector3(side_x, 0.06 + float(layer) * 0.10, front),
            Vector3(1.8, 0.08, 0.65)
        )

    add_collision(
        Vector3(side_x, 0.30, front),
        Vector3(1.8, 0.6, 0.65)
    )

    # Cement bags.
    for layer in range(2):
        for index in range(4):
            add_box(
                "cement",
                Vector3(
                    -side_x + float(index) * 0.35 - 0.52,
                    0.09 + float(layer) * 0.18,
                    front - 1.15
                ),
                Vector3(0.32, 0.16, 0.48)
            )

    add_collision(
        Vector3(-side_x, 0.18, front - 1.15),
        Vector3(1.4, 0.36, 0.48)
    )


func add_box(
    key: String,
    center: Vector3,
    size: Vector3,
    solid: bool = false
) -> void:
    if not groups.has(key):
        groups[key] = []

    groups[key].append(
        Transform3D(
            Basis.from_scale(size),
            center
        )
    )

    if solid:
        add_collision(center, size)


func add_collision(center: Vector3, size: Vector3) -> void:
    var shape := BoxShape3D.new()
    shape.size = size

    var collision := CollisionShape3D.new()
    collision.shape = shape
    collision.position = center

    collision_body.add_child(collision)


func flush_batches() -> void:
    var total: int = 0

    for key in groups:
        var transforms: Array = groups[key]

        if transforms.is_empty():
            continue

        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE
        mesh.material = materials[key]

        var multimesh := MultiMesh.new()
        multimesh.transform_format = MultiMesh.TRANSFORM_3D
        multimesh.mesh = mesh
        multimesh.instance_count = transforms.size()

        for i in range(transforms.size()):
            multimesh.set_instance_transform(i, transforms[i])

        var visual := MultiMeshInstance3D.new()
        visual.name = "ConstructionBatch_" + str(key)
        visual.multimesh = multimesh

        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        add_child(visual)

        total += transforms.size()

    print("[ConstructionSite] Components: ", total)
    print("[ConstructionSite] Material batches: ", groups.size())

    groups.clear()


func create_open_slab(
    width: float,
    depth: float,
    center_z: float,
    y: float
) -> void:
    var left := -width * 0.5
    var right := width * 0.5

    var back := center_z - depth * 0.5
    var front := center_z + depth * 0.5

    var stair_x := width * 0.23
    var half := STAIR_WIDTH * 0.5 + 0.10

    var x1 := stair_x - half
    var x2 := stair_x + half

    var z1 := center_z - STAIR_RUN * 0.5
    var z2 := center_z + STAIR_RUN * 0.5

    slab_section(left, x1, back, front, y)
    slab_section(x2, right, back, front, y)
    slab_section(x1, x2, back, z1, y)
    slab_section(x1, x2, z2, front, y)


func slab_section(
    x1: float,
    x2: float,
    z1: float,
    z2: float,
    y: float
) -> void:
    add_box(
        "concrete",
        Vector3(
            (x1 + x2) * 0.5,
            y,
            (z1 + z2) * 0.5
        ),
        Vector3(x2 - x1, 0.24, z2 - z1),
        true
    )


func create_stairs() -> void:
    var width := minf(10.0, plot_size.x - 3.0)

    var stair_x := width * 0.23
    var start_z := -0.7 - STAIR_RUN * 0.5

    var rise := FLOOR_HEIGHT / float(STAIR_STEPS)
    var tread := STAIR_RUN / float(STAIR_STEPS)

    for floor_index in range(FLOOR_COUNT):
        var base := float(floor_index) * FLOOR_HEIGHT + 0.24

        for step in range(STAIR_STEPS):
            add_box(
                "concrete",
                Vector3(
                    stair_x,
                    base + (float(step) + 0.5) * rise,
                    start_z + (float(step) + 0.5) * tread
                ),
                Vector3(STAIR_WIDTH, rise, tread)
            )

        create_stair_collision(
            stair_x,
            base,
            start_z
        )

    print("[ConstructionSite] Stair flights: ", FLOOR_COUNT)
    print("[ConstructionSite] Batched steps: ", FLOOR_COUNT * STAIR_STEPS)


func create_stair_collision(
    x: float,
    y: float,
    z: float
) -> void:
    var points := PackedVector3Array()

    for side in [-1.0, 1.0]:
        var edge_x := x + float(side) * STAIR_WIDTH * 0.5

        points.append(Vector3(edge_x, y, z))
        points.append(Vector3(edge_x, y - 0.15, z))

        points.append(
            Vector3(
                edge_x,
                y + FLOOR_HEIGHT,
                z + STAIR_RUN
            )
        )

        points.append(
            Vector3(
                edge_x,
                y + FLOOR_HEIGHT - 0.15,
                z + STAIR_RUN
            )
        )

    var shape := ConvexPolygonShape3D.new()
    shape.points = points

    var collision := CollisionShape3D.new()
    collision.shape = shape

    collision_body.add_child(collision)


func create_scaffolding() -> void:
    var width := minf(10.0, plot_size.x - 3.0)
    var depth := minf(8.0, plot_size.y - 4.0)

    var inner := width * 0.5 + 0.05
    var outer := minf(
        inner + 1.1,
        plot_size.x * 0.5 - 0.30
    )

    var scaffold_width := outer - inner
    var center_x := (inner + outer) * 0.5
    var center_z: float = -0.7
    var total_height := FLOOR_COUNT * FLOOR_HEIGHT + 1.2

    # Vertical steel supports.
    for edge in [inner, outer]:
        for index in range(5):
            var z := center_z - depth * 0.5
            z += float(index) * depth / 4.0

            add_box(
                "steel",
                Vector3(float(edge), total_height * 0.5, z),
                Vector3(0.075, total_height, 0.075)
            )

    # Walkable platforms.
    for level in range(1, FLOOR_COUNT + 1):
        var y := float(level) * FLOOR_HEIGHT + 0.18

        add_box(
            "wood",
            Vector3(center_x, y, center_z),
            Vector3(scaffold_width, 0.12, depth),
            true
        )

        # Outer guardrails.
        for rail_height in [0.55, 1.10]:
            add_box(
                "steel",
                Vector3(outer, y + float(rail_height), center_z),
                Vector3(0.06, 0.07, depth),
                true
            )

        # End guardrails.
        for side in [-1.0, 1.0]:
            add_box(
                "steel",
                Vector3(
                    center_x,
                    y + 1.1,
                    center_z + float(side) * depth * 0.5
                ),
                Vector3(scaffold_width, 0.075, 0.075),
                true
            )

    print("[ConstructionSite] Scaffold platforms: ", FLOOR_COUNT)


func create_admin_container() -> void:
    var center := Vector3(
        -plot_size.x * 0.5 + 1.55,
        0,
        -plot_size.y * 0.5 + 2.3
    )

    var w: float = 2.3
    var d: float = 3.6
    var h: float = 2.4

    # Floor and roof.
    add_box(
        "steel",
        center + Vector3(0, 0.015, 0),
        Vector3(w, 0.025, d)
    )

    add_box(
        "fence",
        center + Vector3(0, h, 0),
        Vector3(w + 0.08, 0.12, d + 0.08),
        true
    )

    # Outer wall.
    add_box(
        "fence",
        center + Vector3(-w * 0.5, h * 0.5, 0),
        Vector3(0.08, h, d),
        true
    )

    # Rear wall.
    add_box(
        "fence",
        center + Vector3(0, h * 0.5, -d * 0.5),
        Vector3(w, h, 0.08),
        true
    )

    # Front wall with window opening.
    for side in [-1.0, 1.0]:
        add_box(
            "fence",
            center + Vector3(float(side) * 0.85, h * 0.5, d * 0.5),
            Vector3(0.60, h, 0.08),
            true
        )

    add_box(
        "fence",
        center + Vector3(0, 0.50, d * 0.5),
        Vector3(1.10, 1.0, 0.08),
        true
    )

    add_box(
        "fence",
        center + Vector3(0, 2.10, d * 0.5),
        Vector3(1.10, 0.60, 0.08),
        true
    )

    # Inner wall with free doorway.
    for side in [-1.0, 1.0]:
        add_box(
            "fence",
            center + Vector3(w * 0.5, h * 0.5, float(side) * 1.15),
            Vector3(0.08, h, 1.30),
            true
        )

    add_box(
        "fence",
        center + Vector3(w * 0.5, 2.25, 0),
        Vector3(0.08, 0.30, 1.0),
        true
    )

    # Metal reinforcement ribs.
    for i in range(12):
        add_box(
            "steel",
            center + Vector3(
                -w * 0.5 - 0.06,
                h * 0.5,
                -1.65 + float(i) * 0.30
            ),
            Vector3(0.06, 2.32, 0.035)
        )

    # Window frame.
    for x in [-0.55, 0.55]:
        add_box(
            "steel",
            center + Vector3(float(x), 1.4, d * 0.5),
            Vector3(0.05, 0.8, 0.08)
        )

    # Administrative desk.
    var desk := center + Vector3(-0.45, 0, -0.9)

    add_box(
        "wood",
        desk + Vector3(0, 0.76, 0),
        Vector3(1.25, 0.09, 0.65),
        true
    )

    for x in [-0.55, 0.55]:
        for z in [-0.25, 0.25]:
            add_box(
                "steel",
                desk + Vector3(float(x), 0.37, float(z)),
                Vector3(0.06, 0.74, 0.06)
            )

    # Decorative computer monitor.
    add_box(
        "steel",
        desk + Vector3(0, 1.0, -0.18),
        Vector3(0.45, 0.30, 0.07)
    )

    add_box(
        "steel",
        desk + Vector3(0, 0.85, -0.18),
        Vector3(0.08, 0.15, 0.08)
    )

    # Chair.
    add_box(
        "wood",
        desk + Vector3(0, 0.45, 0.65),
        Vector3(0.42, 0.08, 0.42),
        true
    )

    add_box(
        "steel",
        desk + Vector3(0, 0.25, 0.65),
        Vector3(0.07, 0.50, 0.07)
    )

    add_box(
        "wood",
        desk + Vector3(0, 0.70, 0.85),
        Vector3(0.42, 0.45, 0.08)
    )

    print("[ConstructionSite] Administrative container created.")


func create_masonry() -> void:
    var width := minf(10.0, plot_size.x - 3.0)
    var depth := minf(8.0, plot_size.y - 4.0)

    for level in range(2):
        create_brick_wall(
            Vector3(
                -width * 0.25,
                float(level) * FLOOR_HEIGHT + 0.24,
                -0.7 - depth * 0.5 + 0.30
            ),
            width * 0.40,
            6 - level
        )

    print("[ConstructionSite] Partial masonry created.")


func create_brick_wall(
    origin: Vector3,
    width: float,
    rows: int
) -> void:
    const COURSE: float = 0.15
    const COLUMNS: int = 8

    var brick_width := width / float(COLUMNS)
    var height := float(rows) * COURSE

    # Single wall collision and mortar backing.
    add_box(
        "cement",
        origin + Vector3(0, height * 0.5, 0),
        Vector3(width, height, 0.14),
        true
    )

    for row in range(rows):
        var offset := 0.0

        if row % 2 == 1:
            offset = brick_width * 0.5

        for column in range(COLUMNS + 1):
            var left := (
                -width * 0.5
                + float(column) * brick_width
                - offset
            )

            var right := left + brick_width

            left = maxf(left, -width * 0.5)
            right = minf(right, width * 0.5)

            if right - left <= 0.025:
                continue

            add_box(
                "brick",
                origin + Vector3(
                    (left + right) * 0.5,
                    (float(row) + 0.5) * COURSE,
                    0
                ),
                Vector3(
                    right - left - 0.015,
                    COURSE - 0.012,
                    0.18
                )
            )


func create_cement_mixer() -> void:
    var center := Vector3(
        plot_size.x * 0.5 - 1.9,
        0,
        -plot_size.y * 0.5 + 2.8
    )

    # Frame, support and handle.
    add_box(
        "steel",
        center + Vector3(0, 0.38, 0),
        Vector3(0.90, 0.08, 0.85)
    )

    add_box(
        "steel",
        center + Vector3(0, 0.60, 0),
        Vector3(0.12, 0.65, 0.12)
    )

    add_box(
        "steel",
        center + Vector3(0, 0.45, 0.55),
        Vector3(0.12, 0.10, 0.45)
    )

    # Rounded drum and wheels.
    var combined := ArrayMesh.new()

    var drum_basis := Basis(
        Vector3.RIGHT, deg_to_rad(50.0)
    )

    var drum_center := center + Vector3(0, 0.85, 0)
    var axis := drum_basis.y

    var drum := SurfaceTool.new()
    drum.begin(Mesh.PRIMITIVE_TRIANGLES)

    append_cylinder(
        drum,
        0.42, 0.24, 0.34,
        Transform3D(
            drum_basis,
            drum_center - axis * 0.23
        )
    )

    append_cylinder(
        drum,
        0.25, 0.42, 0.50,
        Transform3D(
            drum_basis,
            drum_center + axis * 0.19
        )
    )

    drum.set_material(materials["brick"])
    drum.commit(combined)

    var steel := SurfaceTool.new()
    steel.begin(Mesh.PRIMITIVE_TRIANGLES)

    # Dark opening detail.
    append_cylinder(
        steel,
        0.24, 0.24, 0.025,
        Transform3D(
            drum_basis,
            drum_center + axis * 0.453
        )
    )

    # Wheels.
    for side in [-1.0, 1.0]:
        append_cylinder(
            steel,
            0.21, 0.21, 0.12,
            Transform3D(
                Basis(Vector3.BACK, PI * 0.5),
                center + Vector3(float(side) * 0.48, 0.21, 0)
            )
        )

    steel.set_material(materials["steel"])
    steel.commit(combined)

    var visual := MeshInstance3D.new()
    visual.name = "CementMixer"
    visual.mesh = combined
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    add_child(visual)

    add_collision(
        center + Vector3(0, 0.55, 0.12),
        Vector3(1.1, 1.1, 1.1)
    )

    print("[ConstructionSite] Cement mixer created.")


func append_cylinder(
    tool: SurfaceTool,
    top_radius: float,
    bottom_radius: float,
    height: float,
    pose: Transform3D
) -> void:
    var mesh := CylinderMesh.new()

    mesh.top_radius = top_radius
    mesh.bottom_radius = bottom_radius
    mesh.height = height
    mesh.radial_segments = 16
    mesh.rings = 0

    tool.append_from(mesh, 0, pose)


func create_container_details() -> void:
    var center := Vector3(
        -plot_size.x * 0.5 + 1.55,
        0,
        -plot_size.y * 0.5 + 2.3
    )

    # Reinforced corner posts.
    for x in [-1.15, 1.15]:
        for z in [-1.8, 1.8]:
            add_box(
                "steel",
                center + Vector3(float(x), 1.2, float(z)),
                Vector3(0.10, 2.42, 0.10)
            )

    # Roof reinforcement.
    for x in [-1.15, 1.15]:
        add_box(
            "steel",
            center + Vector3(float(x), 2.43, 0),
            Vector3(0.10, 0.08, 3.68)
        )

    # Window frame.
    for y in [1.0, 1.8]:
        add_box(
            "steel",
            center + Vector3(0, float(y), 1.85),
            Vector3(1.18, 0.065, 0.09)
        )

    add_box(
        "steel",
        center + Vector3(0, 1.40, 1.85),
        Vector3(0.045, 0.80, 0.08)
    )

    # Door frame.
    for z in [-0.50, 0.50]:
        add_box(
            "steel",
            center + Vector3(1.18, 1.05, float(z)),
            Vector3(0.09, 2.10, 0.08)
        )

    add_box(
        "steel",
        center + Vector3(1.18, 2.10, 0),
        Vector3(0.09, 0.10, 1.08)
    )

    # Office identification.
    add_box(
        "steel",
        center + Vector3(0, 2.12, 1.86),
        Vector3(1.70, 0.25, 0.045)
    )

    var sign := Label3D.new()

    sign.text = "ADMINISTRAÇÃO"
    sign.font_size = 32
    sign.pixel_size = 0.002
    sign.outline_size = 0
    sign.modulate = Color("#e4e8eb")

    sign.position = center + Vector3(0, 2.12, 1.89)

    sign.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(sign)

    # Desk accessories.
    var desk := center + Vector3(-0.45, 0.81, -0.9)

    add_box(
        "steel",
        desk + Vector3(0, 0.025, 0.12),
        Vector3(0.38, 0.035, 0.13)
    )

    add_box(
        "cement",
        desk + Vector3(0.40, 0.025, 0),
        Vector3(0.23, 0.03, 0.30)
    )

    add_box(
        "steel",
        desk + Vector3(-0.43, 0.12, -0.20),
        Vector3(0.18, 0.22, 0.18)
    )

    # Interior ceiling fixture.
    add_box(
        "steel",
        center + Vector3(0, 2.30, 0),
        Vector3(0.72, 0.08, 0.22)
    )

    print("[ConstructionSite] Container details improved.")


func create_work_lights() -> void:
    var lens := StandardMaterial3D.new()

    lens.albedo_color = Color("#c9d0d5")
    lens.emission_enabled = true
    lens.emission = Color("#fff1dc")
    lens.emission_energy_multiplier = 0.0

    materials["lamp_lens"] = lens

    var side := plot_size.x * 0.5 - 0.55

    create_reflector(
        Vector3(-side, 0, 4.4),
        Vector3(0, 0.4, 0.5),
        9.0,
        1.5
    )

    create_reflector(
        Vector3(side, 0, -6.3),
        Vector3(-1.5, 0.6, -6.8),
        7.0,
        1.2
    )

    var container_center := Vector3(
        -plot_size.x * 0.5 + 1.55,
        0,
        -plot_size.y * 0.5 + 2.3
    )

    add_box(
        "lamp_lens",
        container_center + Vector3(0, 2.25, 0),
        Vector3(0.65, 0.035, 0.17)
    )

    print("[ConstructionSite] Dynamic reflectors: ", work_lights.size())


func create_reflector(
    origin: Vector3,
    target: Vector3,
    light_range: float,
    energy: float
) -> void:
    add_box(
        "steel",
        origin + Vector3(0, 1.55, 0),
        Vector3(0.12, 3.1, 0.12),
        true
    )

    add_box(
        "concrete",
        origin + Vector3(0, 0.08, 0),
        Vector3(0.45, 0.16, 0.45)
    )

    add_box(
        "steel",
        origin + Vector3(0, 3.15, 0),
        Vector3(0.45, 0.22, 0.28)
    )

    add_box(
        "lamp_lens",
        origin + Vector3(0, 3.02, 0),
        Vector3(0.38, 0.035, 0.22)
    )

    var light := SpotLight3D.new()

    light.position = origin + Vector3(0, 2.98, 0)
    light.light_color = Color("#fff1dc")
    light.light_energy = energy
    light.spot_range = light_range
    light.spot_angle = 48.0
    light.spot_attenuation = 1.5

    light.shadow_enabled = false
    light.visible = false

    add_child(light)

    light.look_at(
        to_global(target),
        Vector3.UP
    )

    work_lights.append(light)


func bind_site_lights() -> void:
    if site_atmosphere_bound:
        return

    for node in get_tree().root.find_children("*", "Node", true, false):
        if try_bind_site_atmosphere(node):
            return

    if not get_tree().node_added.is_connected(on_site_node_added):
        get_tree().node_added.connect(on_site_node_added)


func on_site_node_added(node: Node) -> void:
    if try_bind_site_atmosphere(node):
        get_tree().node_added.disconnect(on_site_node_added)


func try_bind_site_atmosphere(node: Node) -> bool:
    if not node.has_signal("daylight_changed"):
        return false

    var script := node.get_script() as Script

    if script == null:
        return false

    if script.resource_path != "res://scripts/environment/atmosphere.gd":
        return false

    if not site_atmosphere_bound:
        node.connect("daylight_changed", update_site_daylight)
        site_atmosphere_bound = true

        print("[ConstructionSite] Lighting linked to atmosphere.")

    return true


func update_site_daylight(daylight: float) -> void:
    var enabled := site_lamps_on

    if daylight < 0.18:
        enabled = true
    elif daylight > 0.30:
        enabled = false

    if enabled == site_lamps_on:
        return

    site_lamps_on = enabled

    for light in work_lights:
        light.visible = enabled

    var lens := materials["lamp_lens"] as StandardMaterial3D

    lens.emission_energy_multiplier = 1.3 if enabled else 0.0

    print("[ConstructionSite] Night lighting: ", enabled)
