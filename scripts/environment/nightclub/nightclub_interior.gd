extends Node3D

@export var room_width: float = 9.0
@export var room_depth: float = 9.0

var detail_offset := Vector3.ZERO
var mirror_details: bool = false

var groups: Dictionary = {}
var materials: Dictionary = {}
var collision_body: StaticBody3D


func _ready() -> void:
    collision_body = StaticBody3D.new()
    collision_body.name = "InteriorCollision"
    add_child(collision_body)

    create_materials()
    create_room()
    create_dance_floor()
    create_dj_stage()
    create_first_floor()
    detail_offset = Vector3(0, 3.09, 0)
    mirror_details = true
    create_bar()
    create_bar_shelves()
    mirror_details = false
    detail_offset = Vector3.ZERO
    create_vip_area()
    create_lighting()
    create_club_details()
    create_dj_controller()
    flush_batches()

    set_process(false)
    set_physics_process(false)

    print("[NightclubInterior] Interior initialized.")


func create_materials() -> void:
    create_material("floor", Color("#24252c"))
    create_material("wall", Color("#202128"))
    create_material("metal", Color("#10121a"))
    create_material("sofa", Color("#30203e"))
    create_material("purple", Color("#a855f7"), true)
    create_material("cyan", Color("#22d3ee"), true)
    create_material("hardware", Color("#676d7d"))
    create_material("warm", Color("#ffd6a0"), true)


func create_material(
    key: String,
    color: Color,
    luminous: bool = false
) -> void:

    var material := StandardMaterial3D.new()

    material.albedo_color = color
    material.roughness = 0.85

    if luminous:
        material.shading_mode = (
            BaseMaterial3D.SHADING_MODE_UNSHADED
        )

    materials[key] = material


func box(
    key: String,
    center: Vector3,
    dimensions: Vector3,
    solid: bool = false
) -> void:

    if mirror_details:
        center.x = -center.x

    center += detail_offset

    if not groups.has(key):
        groups[key] = []

    groups[key].append(
        Transform3D(
            Basis.IDENTITY.scaled(dimensions),
            center
        )
    )

    if solid:
        var collider := CollisionShape3D.new()
        var shape := BoxShape3D.new()

        shape.size = dimensions
        collider.shape = shape
        collider.position = center

        collision_body.add_child(collider)


func create_room() -> void:
    # Structural walls and ceiling belong to the building.
    box(
        "floor",
        Vector3(0, 0.012, 0),
        Vector3(room_width, 0.024, room_depth),
        true
    )

func create_dance_floor() -> void:
    var w := room_width * 0.38
    var d := room_depth * 0.40

    box(
        "metal",
        Vector3(0, 0.034, -0.25),
        Vector3(w, 0.02, d)
    )

    for n in range(6):
        var x := -w * 0.5 + w * float(n) / 5.0

        box(
            "purple",
            Vector3(x, 0.049, -0.25),
            Vector3(0.025, 0.01, d)
        )

    for n in range(7):
        var z := -0.25 - d * 0.5 + d * float(n) / 6.0

        box(
            "cyan",
            Vector3(0, 0.049, z),
            Vector3(w, 0.01, 0.025)
        )

func create_dj_stage() -> void:
    var x := room_width * 0.5 - 1.12
    var z := 0.45

    # Elevated platform.
    box(
        "metal",
        Vector3(x, 0.114, z),
        Vector3(2.0, 0.18, 3.0),
        true
    )

    # DJ console with free standing area behind it.
    box(
        "metal",
        Vector3(x - 0.63, 0.729, z),
        Vector3(0.55, 1.05, 2.1),
        true
    )

    # Console top.
    box(
        "floor",
        Vector3(x - 0.63, 1.28, z),
        Vector3(0.65, 0.08, 2.2)
    )

    # Front neon strip.
    box(
        "purple",
        Vector3(x - 0.92, 0.95, z),
        Vector3(0.025, 0.045, 2.05)
    )

    # Speakers.
    for side in [-1.0, 1.0]:
        box(
            "metal",
            Vector3(
                x - 0.65,
                0.75,
                z + float(side) * 1.28
            ),
            Vector3(0.4, 1.1, 0.35),
            true
        )

    create_label(
        "DJ",
        Vector3(
            room_width * 0.5 - 0.25,
            2.26,
            z
        ),
        -PI / 2.0,
        65
    )

    # Prepared position for the future DJ NPC.
    var marker := Marker3D.new()
    marker.name = "DJSpawn"
    marker.position = Vector3(x + 0.35, 0.204, z)
    marker.rotation.y = PI / 2.0
    add_child(marker)

func create_bar() -> void:
    var x := -room_width * 0.5 + 1.1

    box(
        "metal",
        Vector3(x, 0.55, 0),
        Vector3(0.7, 1.1, 3.4),
        true
    )

    box(
        "floor",
        Vector3(x, 1.14, 0),
        Vector3(0.88, 0.08, 3.55)
    )

    box(
        "cyan",
        Vector3(x + 0.36, 0.93, 0),
        Vector3(0.025, 0.045, 3.3)
    )

    for n in range(3):
        var z := -1.0 + float(n)

        box(
            "metal",
            Vector3(x + 0.85, 0.35, z),
            Vector3(0.12, 0.7, 0.12)
        )

        box(
            "sofa",
            Vector3(x + 0.85, 0.75, z),
            Vector3(0.42, 0.15, 0.42),
            true
        )

func create_vip_area() -> void:
    var x := room_width * 0.5 - 0.5
    var z := -room_depth * 0.5 + 1.15

    box(
        "sofa",
        Vector3(x, 0.32, z),
        Vector3(0.85, 0.64, 1.85),
        true
    )

    box(
        "sofa",
        Vector3(x + 0.31, 0.85, z),
        Vector3(0.2, 0.65, 1.85),
        true
    )

    box(
        "metal",
        Vector3(x - 1.0, 0.27, z),
        Vector3(0.55, 0.54, 0.85),
        true
    )

func create_lighting() -> void:
    for side in [-1.0, 1.0]:
        var x: float = float(side) * (room_width * 0.5 - 0.05)

        box(
            "purple",
            Vector3(x, 2.55, 0),
            Vector3(0.04, 0.07, room_depth - 0.4)
        )

        for n in range(4):
            var z := -2.4 + float(n) * 1.6

            box(
                "cyan",
                Vector3(x, 1.95, z),
                Vector3(0.04, 0.85, 0.05)
            )

    if "--disable-nightclub-interior-light" not in OS.get_cmdline_user_args():
        add_light(
            Vector3(0, 2.65, 0),
            Color("#cfbaff")
        )

    create_label(
        "SAÍDA",
        Vector3(0, 2.65, -room_depth * 0.5 + 0.08),
        0.0,
        60
    )

func add_light(
    center: Vector3,
    color: Color
) -> void:

    var light := OmniLight3D.new()

    light.position = center
    light.light_color = color
    light.light_energy = 1.35
    light.omni_range = 4.8
    light.shadow_enabled = false

    add_child(light)


func create_label(
    value: String,
    center: Vector3,
    angle: float,
    text_size: int
) -> void:

    var label := Label3D.new()

    label.text = value
    label.font_size = text_size
    label.pixel_size = 0.006
    label.outline_size = 0
    label.position = center
    label.rotation.y = angle
    label.shaded = false

    add_child(label)




func flush_batches() -> void:
    for key in groups.keys():
        var poses: Array = groups[key]

        var mesh := BoxMesh.new()
        mesh.material = materials[key] as Material

        var multimesh := MultiMesh.new()

        multimesh.transform_format = MultiMesh.TRANSFORM_3D
        multimesh.mesh = mesh
        multimesh.instance_count = poses.size()

        for i in range(poses.size()):
            multimesh.set_instance_transform(i, poses[i])

        var visual := MultiMeshInstance3D.new()

        visual.name = "InteriorBatch_" + str(key)
        visual.multimesh = multimesh

        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        add_child(visual)

    groups.clear()


func create_club_details() -> void:
    # Decorative ceiling tracks.
    for z in [-1.7, 1.7]:
        box(
            "metal",
            Vector3(0, 2.83, float(z)),
            Vector3(room_width * 0.58, 0.14, 0.24)
        )

        box(
            "purple",
            Vector3(0, 2.75, float(z) - 0.075),
            Vector3(room_width * 0.55, 0.025, 0.035)
        )

        box(
            "cyan",
            Vector3(0, 2.75, float(z) + 0.075),
            Vector3(room_width * 0.55, 0.025, 0.035)
        )

    # Acoustic wall panels.
    for side in [-1.0, 1.0]:
        var x: float = float(side) * (
            room_width * 0.5 - 0.12
        )

        for z in [-1.6, 0.0, 1.6]:
            box(
                "wall",
                Vector3(x, 1.55, float(z)),
                Vector3(0.08, 1.4, 1.0)
            )

            for strip in range(5):
                box(
                    "metal",
                    Vector3(
                        x - float(side) * 0.05,
                        1.55,
                        float(z) - 0.4 + float(strip) * 0.2
                    ),
                    Vector3(0.035, 1.35, 0.045)
                )



func create_bar_shelves() -> void:
    var x := -room_width * 0.5 + 0.24

    for level in range(2):
        var y := 1.48 + float(level) * 0.43

        box(
            "metal",
            Vector3(x, y, 0),
            Vector3(0.40, 0.06, 2.7)
        )

        box(
            "warm",
            Vector3(x + 0.19, y - 0.025, 0),
            Vector3(0.025, 0.025, 2.6)
        )

        # Decorative bottle silhouettes.
        for n in range(7):
            var z := -1.05 + float(n) * 0.35
            var height := 0.20 + float(n % 3) * 0.035

            box(
                "hardware",
                Vector3(x, y + 0.03 + height * 0.5, z),
                Vector3(0.10, height, 0.10)
            )

            box(
                "metal",
                Vector3(x, y + height + 0.055, z),
                Vector3(0.045, 0.05, 0.045)
            )


func create_dj_controller() -> void:
    var marker := get_node_or_null("DJSpawn") as Marker3D

    if marker == null:
        push_warning("[Nightclub] DJSpawn not found.")
        return

    var x := marker.position.x - 0.98
    var z := marker.position.z
    var y := marker.position.y + 1.116

    # Controller chassis.
    box(
        "metal",
        Vector3(x, y + 0.035, z),
        Vector3(0.57, 0.07, 1.90)
    )

    box(
        "hardware",
        Vector3(x, y + 0.074, z),
        Vector3(0.54, 0.012, 1.86)
    )

    var dark_parts: Array[Transform3D] = []
    var silver_parts: Array[Transform3D] = []

    # Left and right decks.
    for side in [-1.0, 1.0]:
        var deck_z: float = z + float(side) * 0.58

        dark_parts.append(
            Transform3D(
                Basis.IDENTITY.scaled(
                    Vector3(0.34, 0.035, 0.34)
                ),
                Vector3(x - 0.065, y + 0.095, deck_z)
            )
        )

        silver_parts.append(
            Transform3D(
                Basis.IDENTITY.scaled(
                    Vector3(0.27, 0.012, 0.27)
                ),
                Vector3(x - 0.065, y + 0.118, deck_z)
            )
        )

        dark_parts.append(
            Transform3D(
                Basis.IDENTITY.scaled(
                    Vector3(0.20, 0.012, 0.20)
                ),
                Vector3(x - 0.065, y + 0.13, deck_z)
            )
        )

        # Deck displays.
        box(
            "metal",
            Vector3(x - 0.22, y + 0.09, deck_z + 0.23),
            Vector3(0.10, 0.025, 0.19)
        )

        box(
            "cyan",
            Vector3(x - 0.22, y + 0.106, deck_z + 0.23),
            Vector3(0.075, 0.008, 0.15)
        )

        # Eight performance pads per deck.
        for row in range(2):
            for column in range(4):
                box(
                    "purple" if row == 0 else "cyan",
                    Vector3(
                        x + 0.145 + float(row) * 0.055,
                        y + 0.092,
                        deck_z - 0.12 + float(column) * 0.07
                    ),
                    Vector3(0.043, 0.02, 0.057)
                )

    # Central mixer and knobs.
    for channel in range(3):
        var channel_z := z - 0.15 + float(channel) * 0.15

        for row in range(3):
            dark_parts.append(
                Transform3D(
                    Basis.IDENTITY.scaled(
                        Vector3(0.046, 0.035, 0.046)
                    ),
                    Vector3(
                        x - 0.19 + float(row) * 0.065,
                        y + 0.105,
                        channel_z
                    )
                )
            )

        # Channel fader.
        box(
            "metal",
            Vector3(x + 0.10, y + 0.085, channel_z),
            Vector3(0.17, 0.012, 0.022)
        )

        box(
            "hardware",
            Vector3(x + 0.075, y + 0.101, channel_z),
            Vector3(0.035, 0.020, 0.047)
        )

    # Crossfader.
    box(
        "metal",
        Vector3(x + 0.23, y + 0.085, z),
        Vector3(0.018, 0.012, 0.40)
    )

    box(
        "hardware",
        Vector3(x + 0.23, y + 0.102, z),
        Vector3(0.045, 0.022, 0.055)
    )

    # Static signal indicators.
    for n in range(5):
        box(
            "warm" if n == 4 else "cyan",
            Vector3(
                x - 0.25,
                y + 0.088,
                z - 0.12 + float(n) * 0.05
            ),
            Vector3(0.024, 0.012, 0.032)
        )

    create_round_batch("DJDarkParts", "metal", dark_parts)
    create_round_batch(
        "DJSilverParts",
        "hardware",
        silver_parts
    )

    print("[NightclubDJ] Controller initialized.")


func create_round_batch(
    batch_name: String,
    material_key: String,
    transforms: Array[Transform3D]
) -> void:
    var mesh := CylinderMesh.new()

    mesh.top_radius = 0.5
    mesh.bottom_radius = 0.5
    mesh.height = 1.0
    mesh.radial_segments = 20
    mesh.rings = 1
    mesh.material = materials[material_key] as Material

    var multimesh := MultiMesh.new()

    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = mesh
    multimesh.instance_count = transforms.size()

    for index in range(transforms.size()):
        multimesh.set_instance_transform(
            index,
            transforms[index]
        )

    var visual := MultiMeshInstance3D.new()

    visual.name = batch_name
    visual.multimesh = multimesh
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)


func create_first_floor() -> void:
    for level in range(1, 4):
        detail_offset = Vector3(
            0, float(level - 1) * 3.0, 0
        )

        create_upper_level(level)

    detail_offset = Vector3.ZERO

    print("[Nightclub] Three upper levels initialized.")


func create_upper_level(level: int) -> void:
    var left := -room_width * 0.5
    var hole_width := 1.55
    var upper_y := 3.09
    var stair_center := left + 0.775
    var half_run := 2.6

    box(
        "floor",
        Vector3(hole_width * 0.5, 3.0, 0),
        Vector3(
            room_width - hole_width, 0.18, room_depth
        ),
        true
    )

    var end_length := room_depth * 0.5 - half_run

    for side in [-1.0, 1.0]:
        box(
            "floor",
            Vector3(
                stair_center,
                3.0,
                float(side) * (
                    half_run + end_length * 0.5
                )
            ),
            Vector3(hole_width, 0.18, end_length),
            true
        )

    # The roof is closed only above the third floor.
    if level == 3:
        box(
            "metal",
            Vector3(0, 5.91, 0),
            Vector3(room_width, 0.18, room_depth),
            true
        )

    create_nightclub_stairs(
        stair_center,
        upper_y,
        0.024 if level == 1 else 0.09
    )

    var guard_x := left + hole_width + 0.05

    box(
        "metal",
        Vector3(guard_x, upper_y + 0.95, 0),
        Vector3(0.065, 0.065, 5.2)
    )

    for n in range(7):
        box(
            "metal",
            Vector3(
                guard_x,
                upper_y + 0.46,
                -2.6 + float(n) * 5.2 / 6.0
            ),
            Vector3(0.055, 0.92, 0.055)
        )

    add_stair_collider(
        Vector3(guard_x, upper_y + 0.48, 0),
        Vector3(0.10, 0.96, 5.2)
    )

    # Leave access to the next staircase until the top floor.
    if level == 3:
        box(
            "metal",
            Vector3(stair_center, upper_y + 0.95, 2.65),
            Vector3(hole_width, 0.065, 0.065)
        )

        add_stair_collider(
            Vector3(stair_center, upper_y + 0.48, 2.65),
            Vector3(hole_width, 0.96, 0.10)
        )

    match level:
        1:
            create_upper_vip(upper_y)
        2:
            create_administration_floor(upper_y)
        3:
            create_panorama_floor(upper_y)

func create_nightclub_stairs(
    x: float,
    upper_y: float,
    start_y: float = 0.024
) -> void:
    var rise := upper_y - start_y
    var run := 5.2
    var count := 18
    var step_depth := run / float(count)
    var step_height := rise / float(count)

    # Visual steps without individual colliders.
    for n in range(count):
        var z := 2.6 - (
            float(n) + 0.5
        ) * step_depth

        var y := start_y + (
            float(n) + 0.5
        ) * step_height

        box(
            "metal",
            Vector3(x, y - 0.06, z),
            Vector3(1.35, 0.12, step_depth)
        )

        box(
            "purple",
            Vector3(
                x,
                y - 0.02,
                z + step_depth * 0.5 - 0.012
            ),
            Vector3(1.31, 0.025, 0.025)
        )

    # Single smooth ramp collider.
    var angle := atan2(rise, run)
    var slope_length := sqrt(
        rise * rise + run * run
    )

    var basis := Basis(Vector3.RIGHT, angle)
    var midpoint := Vector3(
        x,
        (start_y + upper_y) * 0.5,
        0
    )

    add_stair_collider(
        midpoint - basis.y * 0.06,
        Vector3(1.35, 0.12, slope_length),
        angle
    )

    # Sloped handrail.
    var rail_center := midpoint + Vector3(
        0.72, 0.90, 0
    )

    if not groups.has("metal"):
        groups["metal"] = []

    groups["metal"].append(
        Transform3D(
            basis * Basis.IDENTITY.scaled(
                Vector3(0.055, 0.055, slope_length)
            ),
            rail_center + detail_offset
        )
    )

    for n in range(7):
        var progress := float(n) / 6.0

        box(
            "metal",
            Vector3(
                x + 0.72,
                start_y + progress * rise + 0.45,
                2.6 - progress * run
            ),
            Vector3(0.055, 0.9, 0.055)
        )

    add_stair_collider(
        midpoint + Vector3(0.74, 0.44, 0),
        Vector3(0.09, 0.85, slope_length),
        angle
    )


func add_stair_collider(
    center: Vector3,
    dimensions: Vector3,
    angle: float = 0.0
) -> void:
    var shape := BoxShape3D.new()
    shape.size = dimensions

    var collider := CollisionShape3D.new()

    collider.shape = shape
    collider.position = center + detail_offset
    collider.rotation.x = angle

    collision_body.add_child(collider)


func create_upper_vip(y: float) -> void:
    # Sofas at the front and rear walls.
    for side in [-1.0, 1.0]:
        var z: float = float(side) * (
            room_depth * 0.5 - 0.6
        )

        box(
            "sofa",
            Vector3(0, y + 0.30, z),
            Vector3(2.6, 0.60, 0.85),
            true
        )

        box(
            "sofa",
            Vector3(
                0,
                y + 0.85,
                z + float(side) * 0.32
            ),
            Vector3(2.6, 0.65, 0.20),
            true
        )

        box(
            "metal",
            Vector3(
                0,
                y + 0.25,
                z - float(side) * 1.05
            ),
            Vector3(1.5, 0.50, 0.60),
            true
        )

    # Decorative ceiling lighting.
    for z in [-1.5, 1.5]:
        box(
            "purple",
            Vector3(0.75, 5.73, float(z)),
            Vector3(room_width * 0.45, 0.04, 0.04)
        )

    create_label(
        "LOUNGE VIP",
        Vector3(0, 5.35, room_depth * 0.5 - 0.08),
        PI,
        80
    )

    # One limited shadowless light.
    if "--disable-nightclub-upper-light" not in OS.get_cmdline_user_args():
        var light := OmniLight3D.new()

        light.position = Vector3(0.8, 5.38, 0)
        light.light_color = Color("#d5b9ff")
        light.light_energy = 0.85
        light.omni_range = 3.4
        light.shadow_enabled = false

        add_child(light)


func create_administration_floor(y: float) -> void:
    var x := room_width * 0.5 - 1.1

    # Office desk.
    box(
        "metal",
        Vector3(x, y + 0.40, -1.4),
        Vector3(0.85, 0.80, 2.2),
        true
    )

    # Computer screens.
    for n in range(2):
        var z := -1.85 + float(n) * 0.8

        box(
            "metal",
            Vector3(x, y + 1.05, z),
            Vector3(0.10, 0.42, 0.60)
        )

        box(
            "cyan",
            Vector3(x - 0.06, y + 1.05, z),
            Vector3(0.015, 0.34, 0.52)
        )

    # Decorative network racks.
    for n in range(2):
        var z := 1.1 + float(n)

        box(
            "metal",
            Vector3(x, y + 0.95, z),
            Vector3(0.65, 1.90, 0.65),
            true
        )

        for row in range(6):
            box(
                "cyan",
                Vector3(
                    x - 0.34,
                    y + 0.35 + float(row) * 0.22,
                    z
                ),
                Vector3(0.025, 0.035, 0.18)
            )

    box(
        "cyan",
        Vector3(0.7, y + 2.60, 0),
        Vector3(3.2, 0.04, 0.055)
    )

    create_label(
        "ADMINISTRAÇÃO",
        Vector3(
            0, y + 2.2,
            room_depth * 0.5 - 0.12
        ) + detail_offset,
        PI,
        65
    )


func create_panorama_floor(y: float) -> void:
    var x := room_width * 0.5 - 1.35

    for z in [-1.7, 0.0, 1.7]:
        box(
            "sofa",
            Vector3(x, y + 0.30, float(z)),
            Vector3(0.85, 0.60, 1.45),
            true
        )

        box(
            "sofa",
            Vector3(x - 0.32, y + 0.82, float(z)),
            Vector3(0.20, 0.65, 1.45),
            true
        )

        box(
            "metal",
            Vector3(x + 0.92, y + 0.25, float(z)),
            Vector3(0.50, 0.50, 0.65),
            true
        )

    # Static ceiling accents.
    for z in [-1.6, 1.6]:
        box(
            "purple",
            Vector3(0.75, y + 2.60, float(z)),
            Vector3(3.20, 0.04, 0.045)
        )

    create_label(
        "SKY LOUNGE",
        Vector3(
            0, y + 2.2,
            room_depth * 0.5 - 0.12
        ) + detail_offset,
        PI,
        70
    )
