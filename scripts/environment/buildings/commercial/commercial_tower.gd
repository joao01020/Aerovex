extends RefCounted

const TowerEntrance = preload(
    "res://scripts/environment/buildings/commercial/tower_entrance.gd"
)

const TOWERS := {
    Vector3(-78.5, 0, -29.5): Vector3(65.0, 11.0, 4.0),
    Vector3(-29.5, 0, 6.5): Vector3(110.0, 12.0, 7.0),
    Vector3(6.5, 0, 42.5): Vector3(85.0, 11.0, 5.0)
}

const FRAME := Color("#b8c0c5")
const GLASS := Color("#7895a8")
const CONCRETE := Color("#a3a9ad")
const DARK := Color("#48535c")

var city: Node3D


func _init(owner: Node3D) -> void:
    city = owner


func generate(origin: Vector3) -> void:

    if (
        origin.is_equal_approx(Vector3(-29.5, 0, 6.5))
        and "--disable-central-tower" in OS.get_cmdline_user_args()
    ):
        print("[TowerBenchmark] Central tower disabled.")
        return

    var configuration: Vector3 = TOWERS[origin]

    # RELOCATED CENTRAL TOWER
    if origin.is_equal_approx(Vector3(-29.5, 0, 6.5)):
        origin = Vector3(0, 0, -36)
        print("[CommercialTower] Central tower relocated.")

    var height := configuration.x
    var width := configuration.y
    var levels := int(configuration.z)

    var podium_height := 4.0
    var spire_height := height * 0.075
    var body_height := height - podium_height - spire_height

    create_podium(origin, width, podium_height)

    var current_y := podium_height

    for level in range(levels):
        var progress := float(level) / float(levels - 1)

        var level_height := body_height / float(levels)
        var level_width := width * lerpf(0.92, 0.22, progress)
        var level_depth := level_width * 0.82

        var offset := Vector3(
            sin(float(level) * 1.8) * 0.35,
            current_y,
            cos(float(level) * 1.3) * 0.30
        )

        create_level(
            origin + offset,
            level_width,
            level_depth,
            level_height
        )

        current_y += level_height

    create_spire(
        origin + Vector3(0, current_y + 0.2, 0),
        spire_height
    )

    print(
        "[CommercialTower] Position: ", origin,
        " | Height: ", height,
        " | Levels: ", levels
    )


func create_podium(
    origin: Vector3,
    width: float,
    height: float
) -> void:
    concrete_box(
        origin + Vector3(0, height * 0.5 + 0.2, 0),
        Vector3(width, height, width),
        CONCRETE
    )

    for side in [-1.0, 1.0]:
        glass_box(
            origin + Vector3(0, 2.0, side * (width * 0.5 + 0.035)),
            Vector3(width * 0.88, 3.0, 0.07)
        )

        glass_box(
            origin + Vector3(side * (width * 0.5 + 0.035), 2.0, 0),
            Vector3(0.07, 3.0, width * 0.88)
        )

    TowerEntrance.create(city, origin, width)

    box(
        origin + Vector3(0, 3.1, -width * 0.5 - 0.55),
        Vector3(4.5, 0.18, 1.2),
        FRAME,
        true
    )


func create_level(
    base: Vector3,
    width: float,
    depth: float,
    height: float
) -> void:
    var center := base + Vector3(0, height * 0.5 + 0.2, 0)

    concrete_box(
        center,
        Vector3(width, height, depth),
        CONCRETE
    )

    # Continuous glass panels.
    for side in [-1.0, 1.0]:
        glass_box(
            center + Vector3(0, 0, side * (depth * 0.5 + 0.035)),
            Vector3(width * 0.94, height - 0.18, 0.07),
            0.0
        )

        glass_box(
            center + Vector3(side * (width * 0.5 + 0.035), 0, 0),
            Vector3(0.07, height - 0.18, depth * 0.94),
            0.0
        )

    create_vertical_frames(center, width, depth, height)

    # Horizontal floor divisions.
    var floors := maxi(1, floori(height / 3.2))

    create_night_windows(
        center,
        width,
        depth,
        height,
        floors
    )


    for floor_index in range(1, floors):
        var y := height * float(floor_index) / float(floors)

        box(
            base + Vector3(0, y + 0.2, 0),
            Vector3(width + 0.18, 0.09, depth + 0.18),
            FRAME
        )

    # Metallic setback crown.
    box(
        base + Vector3(0, height + 0.16, 0),
        Vector3(width + 0.22, 0.16, depth + 0.22),
        FRAME
    )



func create_night_windows(
    center: Vector3,
    width: float,
    depth: float,
    height: float,
    floors: int
) -> void:

    var columns := maxi(
        3, roundi(width / 1.25)
    )

    var total := 4 * columns * floors

    var target := clampi(
        roundi(total * 0.015), 1, 2
    )

    target = mini(target, 126 - int(city.get_meta("commercial_pair_count", 0)))
    if target <= 0:
        return

    var rng := RandomNumberGenerator.new()
    rng.seed = hash(center)

    var selected: Dictionary = {}

    while selected.size() < target * 2:
        selected[
            rng.randi_range(0, total - 1)
        ] = true

    var pair_base := int(
        city.get_meta("commercial_pair_count", 0)
    )

    city.set_meta(
        "commercial_pair_count",
        pair_base + target
    )

    var keys := selected.keys()

    for slot in range(keys.size()):

        var index := int(keys[slot])

        var pair_id := pair_base + slot % target

        var state := 1 if slot < target else 0

        var lighting_state := (
            float(2 + pair_id * 2 + state) / 255.0
        )

        var face := floori(
            float(index) / float(columns * floors)
        )

        var cell := index % (columns * floors)

        var row := floori(
            float(cell) / float(columns)
        )

        var column := cell % columns

        var front := face < 2

        var side := (
            -1.0 if face % 2 == 0 else 1.0
        )

        var span := width if front else depth

        var left := maxf(
            -span * 0.47,
            (
                float(column)
                / float(columns) - 0.5
            ) * span * 0.96 + 0.07
        )

        var right := minf(
            span * 0.47,
            (
                float(column + 1)
                / float(columns) - 0.5
            ) * span * 0.96 - 0.07
        )

        var x := (left + right) * 0.5

        var y := height * (
            (float(row) + 0.5)
            / float(floors) - 0.5
        )

        var h := height / float(floors) - 0.20

        var w := right - left

        if front:

            glass_box(
                center + Vector3(
                    x, y,
                    side * (depth * 0.5 + 0.075)
                ),
                Vector3(w, h, 0.006),
                lighting_state
            )

        else:

            glass_box(
                center + Vector3(
                    side * (width * 0.5 + 0.075),
                    y, x
                ),
                Vector3(0.006, h, w),
                lighting_state
            )

    print(
        "[TowerWindows] Glass cells: ", total,
        " | Illuminated: ", target
    )


func create_vertical_frames(
    center: Vector3,
    width: float,
    depth: float,
    height: float
) -> void:
    var columns := maxi(3, roundi(width / 1.25))

    for side in [-1.0, 1.0]:
        for column in range(columns + 1):
            var progress := float(column) / float(columns) - 0.5

            box(
                center + Vector3(
                    progress * width * 0.96,
                    0,
                    side * (depth * 0.5 + 0.10)
                ),
                Vector3(0.12, height, 0.14),
                FRAME
            )

            box(
                center + Vector3(
                    side * (width * 0.5 + 0.10),
                    0,
                    progress * depth * 0.96
                ),
                Vector3(0.14, height, 0.12),
                FRAME
            )


func create_spire(base: Vector3, height: float) -> void:
    var lower_height := height * 0.55
    var upper_height := height - lower_height - 2.0

    box(
        base + Vector3.UP * lower_height * 0.5,
        Vector3(0.65, lower_height, 0.65),
        FRAME,
        true
    )

    box(
        base + Vector3.UP * (lower_height + upper_height * 0.5),
        Vector3(0.25, upper_height, 0.25),
        FRAME,
        true
    )

    city.call(
        "register_rooftop_antenna",
        base + Vector3.UP * (height - 1.0),
        FRAME
    )


func glass_box(
    position_value: Vector3,
    size_value: Vector3,
    lighting_state: float = 0.0
) -> void:

    var color := GLASS
    color.a = lighting_state

    city.call(
        "create_glass",
        position_value,
        size_value,
        color
    )


func concrete_box(
    position_value: Vector3,
    size_value: Vector3,
    color: Color
) -> void:
    city.call(
        "create_building_concrete",
        position_value,
        size_value,
        color
    )


func box(
    position_value: Vector3,
    size_value: Vector3,
    color: Color,
    collision: bool = false
) -> void:
    city.call(
        "create_box",
        position_value,
        size_value,
        color,
        collision
    )
