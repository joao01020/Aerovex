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
    # VIELA_DANCE_LIGHTS_V1
    # Existing room floor is preserved.

    var lights: Array[SpotLight3D] = []

    for side in [-1.0, 1.0]:
        var x := float(side) * 1.20
        var z := float(side) * 1.70

        # Ceiling-mounted fixture.
        box(
            "metal",
            Vector3(x, 2.67, z),
            Vector3(0.30, 0.20, 0.26)
        )

        box(
            "purple" if side < 0.0 else "cyan",
            Vector3(x, 2.56, z),
            Vector3(0.16, 0.025, 0.16)
        )

        if "--disable-nightclub-dance-lights" in OS.get_cmdline_user_args():
            continue

        var light := SpotLight3D.new()
        light.name = "VielaDanceLight"
        light.position = Vector3(x, 2.52, z)

        light.light_color = (
            Color("#b45cff")
            if side < 0.0
            else Color("#38c8ff")
        )

        light.light_energy = 1.15
        light.spot_range = 4.0
        light.spot_angle = 28.0
        light.spot_attenuation = 1.25
        light.shadow_enabled = false

        add_child(light)
        lights.append(light)

        light.look_at(
            to_global(Vector3(0, 0.03, 0)),
            Vector3.UP
        )

    if lights.is_empty():
        return

    var timer := Timer.new()
    timer.name = "VielaDanceLightingTimer"
    timer.wait_time = 0.083

    timer.timeout.connect(
        func() -> void:
            var camera := get_viewport().get_camera_3d()

            if camera == null:
                return

            var nearby := (
                camera.global_position.distance_squared_to(
                    global_position
                ) < 625.0
            )

            var t := float(Time.get_ticks_msec()) * 0.001

            for i in range(lights.size()):
                var light := lights[i]

                light.visible = nearby

                if not nearby:
                    continue

                var phase := t * 0.65 + float(i) * PI

                var target := Vector3(
                    sin(phase) * 1.35,
                    0.03,
                    cos(phase * 0.7) * 1.20
                )

                if target.distance_to(light.position) > 0.1:
                    light.look_at(
                        to_global(target),
                        Vector3.UP
                    )

                light.light_energy = (
                    1.05 + sin(phase) * 0.20
                )
    )

    add_child(timer)
    timer.start()

    print("[VielaDanceLights] Two shadowless spotlights initialized.")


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

    create_hacker_display()

    # Prepared position for the future DJ NPC.
    var marker := Marker3D.new()
    marker.name = "DJSpawn"
    marker.position = Vector3(x + 0.35, 0.204, z)
    marker.rotation.y = PI / 2.0
    add_child(marker)

    # VIELA_SPEAKER_GRILLES_V1
    preload("res://scripts/environment/nightclub/viela_bar_details.gd").new().speakers(self, x, z)


func create_bar() -> void:
    # VIELA_BAR_PASSAGE_V2
    var x := -room_width * 0.5 + 1.83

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

    preload("res://scripts/environment/nightclub/viela_bar_details.gd").new().bar_glasses(
        self, x, detail_offset, mirror_details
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

    flush_spatial_batches()
    return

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

    # VIELA_SPIRIT_ATLAS_V1
    preload("res://scripts/environment/nightclub/viela_bar_details.gd").new().shelves(
        self, room_width, detail_offset, mirror_details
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
    detail_offset = Vector3.ZERO

    create_upper_level(1)
    create_rooftop_terrace()

    detail_offset = Vector3.ZERO

    print("[PulseRooftop] Terrace initialized.")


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

    create_upper_vip(upper_y)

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
    create_rooftop_clutter(y)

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
    # One limited shadowless light.
    if "--disable-nightclub-upper-light" not in OS.get_cmdline_user_args():
        var light := OmniLight3D.new()

        light.position = Vector3(0.8, 5.38, 0)
        light.light_color = Color("#d5b9ff")
        light.light_energy = 0.60
        light.omni_range = 2.7
        light.shadow_enabled = false

        add_child(light)


func flush_spatial_batches() -> void:
    var original_batches := groups.size()
    var created_batches := 0
    var total_instances := 0

    for key in groups.keys():
        var poses: Array = groups[key]

        if poses.is_empty():
            continue

        # One mesh resource shared across all floors.
        var mesh := BoxMesh.new()
        mesh.material = materials[key] as Material

        var sectors: Dictionary = {}

        for pose in poses:
            var transform_value: Transform3D = pose

            var floor_index := clampi(
                floori(transform_value.origin.y / 3.0),
                0,
                3
            )

            if not sectors.has(floor_index):
                sectors[floor_index] = []

            sectors[floor_index].append(transform_value)

        for floor_index in sectors.keys():
            var instances: Array = sectors[floor_index]

            var multimesh := MultiMesh.new()
            multimesh.transform_format = MultiMesh.TRANSFORM_3D
            multimesh.mesh = mesh
            multimesh.instance_count = instances.size()

            for index in range(instances.size()):
                multimesh.set_instance_transform(
                    index,
                    instances[index]
                )

            var visual := MultiMeshInstance3D.new()

            visual.name = "PulseFloor_%d_%s" % [
                floor_index,
                str(key)
            ]

            visual.multimesh = multimesh
            visual.cast_shadow = (
                GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            )

            visual.set_meta("pulse_floor", floor_index)

            add_child(visual)

            created_batches += 1
            total_instances += instances.size()

    groups.clear()

    print(
        "[PulseSpatialBatch] Original: ",
        original_batches,
        " | Spatial: ", created_batches,
        " | Instances: ", total_instances
    )


func create_rooftop_terrace() -> void:
    var half_w := room_width * 0.5
    var half_d := room_depth * 0.5
    var floor_y := 3.09

    # Covered area above the existing mirrored bar.
    var cover_width := room_width * 0.40
    var cover_x := half_w - cover_width * 0.5

    create_rooftop_glass(
        cover_x,
        cover_width,
        room_depth,
        floor_y
    )

    # Four structural columns.
    for sx in [-1.0, 1.0]:
        for sz in [-1.0, 1.0]:
            box(
                "metal",
                Vector3(
                    cover_x + float(sx) *
                        (cover_width * 0.5 - 0.12),
                    floor_y + 1.335,
                    float(sz) * (half_d - 0.15)
                ),
                Vector3(0.16, 2.67, 0.16),
                true
            )

    # Perimeter guardrails.
    for side in [-1.0, 1.0]:
        var x := float(side) * (half_w - 0.08)
        var z := float(side) * (half_d - 0.08)

        box(
            "metal",
            Vector3(x, floor_y + 0.95, 0),
            Vector3(0.07, 0.07, room_depth),
            true
        )

        box(
            "metal",
            Vector3(0, floor_y + 0.95, z),
            Vector3(room_width, 0.07, 0.07),
            true
        )

        for n in range(9):
            var progress := float(n) / 8.0

            box(
                "metal",
                Vector3(
                    x,
                    floor_y + 0.48,
                    lerpf(-half_d, half_d, progress)
                ),
                Vector3(0.055, 0.96, 0.055)
            )

            box(
                "metal",
                Vector3(
                    lerpf(-half_w, half_w, progress),
                    floor_y + 0.48,
                    z
                ),
                Vector3(0.055, 0.96, 0.055)
            )

        # Simple continuous safety collision.
        add_stair_collider(
            Vector3(x, floor_y + 0.48, 0),
            Vector3(0.10, 0.96, room_depth)
        )

        add_stair_collider(
            Vector3(0, floor_y + 0.48, z),
            Vector3(room_width, 0.96, 0.10)
        )

    # Warm ceiling accents above the bar.
    for z in [-1.8, 1.8]:
        box(
            "warm",
            Vector3(cover_x, 5.73, float(z)),
            Vector3(cover_width * 0.50, 0.018, 0.02)
        )

    print("[PulseRooftop] Covered bar and open terrace created.")

    # VIELA_BEER_FRIDGE_V1
    preload("res://scripts/environment/nightclub/viela_bar_details.gd").new().fridge(
        self, Vector3(room_width * 0.5 - 0.42, floor_y, room_depth * 0.5 - 0.95)
    )


func create_hacker_display() -> void:
    var display := preload(
        "res://scripts/environment/nightclub/hacker_display.gd"
    ).new()

    display.name = "PulseHackerDisplay"

    display.position = Vector3(
        room_width * 0.5 - 0.16,
        2.10,
        0.45
    )

    display.rotation.y = -PI / 2.0

    add_child(display)


# PULSE_GLASS_ROOFTOP_V1
func create_rooftop_glass(
    center_x: float,
    width: float,
    depth: float,
    floor_y: float
) -> void:
    var material := StandardMaterial3D.new()

    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.albedo_color = Color(0.12, 0.20, 0.25, 0.12)
    material.roughness = 0.65
    material.metallic = 0.0
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = material

    var roof_y := 5.85
    var height := roof_y - floor_y
    var middle_y := floor_y + height * 0.5
    var outer_x := center_x + width * 0.5 - 0.08
    var inner_x := center_x - width * 0.5 + 0.08

    # Transparent ceiling.
    add_rooftop_glass_panel(
        mesh,
        Vector3(center_x, roof_y, 0),
        Vector3(width, 0.035, depth)
    )

    # Outer glass wall.
    add_rooftop_glass_panel(
        mesh,
        Vector3(outer_x, middle_y, 0),
        Vector3(0.035, height, depth)
    )

    # Front and rear glass walls.
    for side in [-1.0, 1.0]:
        add_rooftop_glass_panel(
            mesh,
            Vector3(
                center_x,
                middle_y,
                float(side) * (depth * 0.5 - 0.08)
            ),
            Vector3(width, height, 0.035)
        )

    # Interior glass wall with central entrance.
    var entrance_width := 1.60
    var segment := (depth - entrance_width) * 0.5

    for side in [-1.0, 1.0]:
        add_rooftop_glass_panel(
            mesh,
            Vector3(
                inner_x,
                middle_y,
                float(side) * (
                    entrance_width * 0.5 + segment * 0.5
                )
            ),
            Vector3(0.035, height, segment)
        )

    # Thin ceiling frames.
    for side in [-1.0, 1.0]:
        box(
            "metal",
            Vector3(
                center_x + float(side) * (width * 0.5 - 0.04),
                roof_y,
                0
            ),
            Vector3(0.08, 0.08, depth)
        )

    for n in range(5):
        var z := lerpf(
            -depth * 0.5,
            depth * 0.5,
            float(n) / 4.0
        )

        box(
            "metal",
            Vector3(center_x, roof_y, z),
            Vector3(width, 0.08, 0.08)
        )

    # Vertical frames along the outer wall.
    for n in range(5):
        var z := lerpf(
            -depth * 0.5 + 0.08,
            depth * 0.5 - 0.08,
            float(n) / 4.0
        )

        box(
            "metal",
            Vector3(outer_x, middle_y, z),
            Vector3(0.065, height, 0.065)
        )

    print("[PulseGlass] Glass pavilion initialized.")


func add_rooftop_glass_panel(
    mesh: BoxMesh,
    center: Vector3,
    dimensions: Vector3
) -> void:
    var visual := MeshInstance3D.new()
    visual.name = "PulseGlassPanel"
    visual.mesh = mesh
    visual.position = center
    visual.scale = dimensions

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)

    add_stair_collider(center, dimensions)


# BAR_CLUTTER_V1
func create_rooftop_clutter(y: float) -> void:
    var clutter := preload(
        "res://scripts/environment/props/bar_clutter.gd"
    ).new()

    for side in [-1.0, 1.0]:
        var sofa_z := float(side) * (
            room_depth * 0.5 - 0.6
        )

        var table_z := sofa_z - float(side) * 1.05

        clutter.ashtray(
            Vector3(-0.32, y + 0.50, table_z),
            float(side) * 0.8
        )

        clutter.bottle(
            Vector3(0.35, y + 0.50, table_z + 0.10),
            float(side) * 1.5,
            false,
            side > 0.0
        )

    clutter.flush(self, "VielaRooftopClutter")
