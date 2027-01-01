extends RefCounted

static var meshes: Dictionary = {}

var batches: Dictionary = {}


static func prepare_resources() -> void:
    if not meshes.is_empty():
        return

    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.roughness = 0.85

    var cylinder := CylinderMesh.new()
    cylinder.top_radius = 0.5
    cylinder.bottom_radius = 0.5
    cylinder.height = 1.0
    cylinder.radial_segments = 12
    cylinder.rings = 0
    cylinder.material = material

    meshes["cylinder"] = cylinder

    var ring := TorusMesh.new()
    ring.inner_radius = 0.39
    ring.outer_radius = 0.50
    ring.rings = 12
    ring.ring_segments = 6
    ring.material = material

    meshes["ring"] = ring


func part(
    kind: String,
    origin: Vector3,
    dimensions: Vector3,
    color: Color,
    rotation_basis: Basis = Basis.IDENTITY
) -> void:
    if not batches.has(kind):
        batches[kind] = []

    batches[kind].append({
        "transform": Transform3D(
            rotation_basis * Basis.from_scale(dimensions),
            origin
        ),
        "color": color
    })


func ashtray(origin: Vector3, angle: float = 0.0) -> void:
    var dark := Color("#303238")

    # Solid bottom.
    part(
        "cylinder",
        origin + Vector3(0, 0.009, 0),
        Vector3(0.13, 0.018, 0.13),
        dark
    )

    # Raised circular edge.
    part(
        "ring",
        origin + Vector3(0, 0.023, 0),
        Vector3(0.14, 0.20, 0.14),
        dark
    )

    # Ash deposits.
    for n in range(4):
        var a := angle + float(n) * 1.57

        part(
            "cylinder",
            origin + Vector3(
                cos(a) * 0.024,
                0.020,
                sin(a) * 0.024
            ),
            Vector3(0.019, 0.004, 0.015),
            Color("#77736d")
        )

    # Two discarded cigarette butts.
    for n in range(2):
        var a := angle + float(n) * 2.1

        var direction := Vector3(
            cos(a), 0, sin(a)
        )

        var basis := Basis(
            Vector3.UP.cross(direction).normalized(),
            direction,
            Vector3.UP
        )

        var center := origin + Vector3(
            float(n) * 0.025 - 0.012,
            0.026,
            0
        )

        part(
            "cylinder",
            center,
            Vector3(0.008, 0.025, 0.008),
            Color("#c7c0ad"),
            basis
        )

        part(
            "cylinder",
            center + direction * 0.017,
            Vector3(0.008, 0.010, 0.008),
            Color("#ad7542"),
            basis
        )


func bottle(
    origin: Vector3,
    angle: float,
    fallen: bool = false,
    green: bool = false
) -> void:
    var color := (
        Color("#31573a")
        if green
        else Color("#634020")
    )

    var basis := Basis(Vector3.UP, angle)

    if fallen:
        basis = basis * Basis(
            Vector3.FORWARD,
            PI * 0.5
        )

    var base := origin

    if fallen:
        base.y += 0.032

    # Bottle body.
    part(
        "cylinder",
        base + basis * Vector3(0, 0.075, 0),
        Vector3(0.064, 0.15, 0.064),
        color,
        basis
    )

    # Shoulder.
    part(
        "cylinder",
        base + basis * Vector3(0, 0.158, 0),
        Vector3(0.047, 0.020, 0.047),
        color,
        basis
    )

    # Neck.
    part(
        "cylinder",
        base + basis * Vector3(0, 0.197, 0),
        Vector3(0.025, 0.065, 0.025),
        color,
        basis
    )

    # Fictional paper label.
    part(
        "cylinder",
        base + basis * Vector3(0, 0.085, 0),
        Vector3(0.065, 0.055, 0.065),
        Color("#c3b58c") if green else Color("#79544a"),
        basis
    )

    # Bottle lip.
    part(
        "cylinder",
        base + basis * Vector3(0, 0.233, 0),
        Vector3(0.030, 0.009, 0.030),
        color,
        basis
    )


func flush(parent: Node3D, prefix: String) -> void:
    prepare_resources()

    var total := 0

    for kind in batches:
        var entries: Array = batches[kind]

        if entries.is_empty():
            continue

        var mm := MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.use_colors = true
        mm.mesh = meshes[kind] as Mesh
        mm.instance_count = entries.size()

        for n in range(entries.size()):
            mm.set_instance_transform(
                n, entries[n]["transform"]
            )

            mm.set_instance_color(
                n, entries[n]["color"]
            )

        var visual := MultiMeshInstance3D.new()
        visual.name = prefix + "_" + str(kind)
        visual.multimesh = mm
        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        parent.add_child(visual)

        total += entries.size()

    print(
        "[BarClutter] ", prefix,
        " | Parts: ", total,
        " | Batches: ", batches.size()
    )

    batches.clear()
