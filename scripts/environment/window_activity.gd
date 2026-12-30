extends Timer

const RESIDENTIAL = preload(
    "res://assets/materials/environment/residential_window_lighting.tres"
)

const SPILL = preload(
    "res://assets/materials/environment/residential_window_spill.tres"
)

const MIN_INTERVAL := 25.0
const MAX_INTERVAL := 60.0

const MIN_REPLACEMENT := 6.0
const MAX_REPLACEMENT := 14.0

const DOUBLE_CHANCE := 0.20

var atmosphere: Node

var rng := RandomNumberGenerator.new()

var commercial_bits := PackedInt32Array()
var residential_bits := PackedInt32Array()

var commercial_states: Dictionary = {}
var residential_states: Dictionary = {}

var pending: Array[Vector2i] = []

const DRONE_TRIGGER_DISTANCE := 12.0

var proximity_used := false
var proximity_timer: Timer



func _ready() -> void:

    one_shot = true

    rng.randomize()

    commercial_bits.resize(11)
    residential_bits.resize(11)

    timeout.connect(update_windows)

    apply_bits(0)
    apply_bits(1)

    schedule_next()

    print("[WindowActivity] Individual mode enabled.")

    proximity_timer = Timer.new()

    proximity_timer.wait_time = 1.0

    proximity_timer.timeout.connect(
        check_drone_proximity
    )

    add_child(proximity_timer)

    proximity_timer.start()



func schedule_next() -> void:

    start(
        rng.randf_range(
            MIN_INTERVAL, MAX_INTERVAL
        )
    )


func apply_bits(sector: int) -> void:

    if sector == 0:

        var material := atmosphere.get(
            "glass_material"
        ) as ShaderMaterial

        if material != null:

            material.set_shader_parameter(
                "window_activity_bits",
                commercial_bits
            )

    else:

        RESIDENTIAL.set_shader_parameter(
            "window_activity_bits",
            residential_bits
        )

        SPILL.set_shader_parameter(
            "window_activity_bits",
            residential_bits
        )


func flip_window(
    sector: int,
    index: int
) -> void:

    var word := floori(
        float(index) / 24.0
    )

    var bit := 1 << (index % 24)

    if sector == 0:

        commercial_bits[word] ^= bit

    else:

        residential_bits[word] ^= bit

    apply_bits(sector)


func get_city() -> Node3D:

    return atmosphere.get_node_or_null(
        "../City"
    ) as Node3D


func get_states(sector: int) -> Dictionary:

    return (
        commercial_states
        if sector == 0
        else residential_states
    )


func get_pair_count(sector: int) -> int:

    var city := get_city()

    if city == null:
        return 0

    var meta_name := (
        "commercial_pair_count"
        if sector == 0
        else "residential_pair_count"
    )

    return int(
        city.get_meta(meta_name, 0)
    )


func turn_off(
    sector: int,
    pair_id: int,
    replace_after: bool
) -> bool:

    var states := get_states(sector)

    var current := int(
        states.get(pair_id, 1)
    )

    if current < 0:
        return false

    flip_window(
        sector,
        pair_id * 2 + current
    )

    # Both windows are now off.

    states[pair_id] = -1

    if replace_after:

        pending.append(
            Vector2i(
                sector,
                pair_id * 2 + 1 - current
            )
        )

        print(
            "[WindowActivity] Window change started."
        )

    else:

        print(
            "[WindowActivity] Window left dark."
        )

    return true


func turn_on(
    sector: int,
    pair_id: int,
    state: int
) -> void:

    var states := get_states(sector)

    if int(states.get(pair_id, 1)) >= 0:
        return

    flip_window(
        sector,
        pair_id * 2 + state
    )

    states[pair_id] = state

    print(
        "[WindowActivity] Window turned on."
    )


func begin_change(sector: int) -> bool:

    var count := get_pair_count(sector)

    if count <= 0:
        return false

    var states := get_states(sector)

    var lit: Array[int] = []
    var dark: Array[int] = []

    for i in range(count):

        if int(states.get(i, 1)) < 0:
            dark.append(i)
        else:
            lit.append(i)

    # Prevent excessive darkness.

    var max_dark := maxi(
        1,
        floori(float(count) * 0.20)
    )

    var choice := rng.randf()

    # Relight a previously dark window.

    if not dark.is_empty() and (
        choice < 0.10
        or dark.size() >= max_dark
        or lit.is_empty()
    ):

        var pair_id := dark[
            rng.randi_range(0, dark.size() - 1)
        ]

        turn_on(
            sector,
            pair_id,
            rng.randi_range(0, 1)
        )

        return true

    if lit.is_empty():
        return false

    var pair_id := lit[
        rng.randi_range(0, lit.size() - 1)
    ]

    # Sometimes turn off without replacement.

    var replace_after := rng.randf() < 0.67

    return turn_off(
        sector,
        pair_id,
        replace_after
    )


func update_windows() -> void:

    if not is_instance_valid(atmosphere):
        return

    # Complete a previous window change.

    if not pending.is_empty():

        var item: Vector2i = pending.pop_front()

        var pair_id := floori(
            float(item.y) / 2.0
        )

        turn_on(
            item.x,
            pair_id,
            item.y % 2
        )

        if not pending.is_empty():

            start(
                rng.randf_range(4.0, 9.0)
            )

        else:

            schedule_next()

        return

    var daylight_value := float(
        atmosphere.call("get_daylight")
    )

    if daylight_value >= 0.65:

        schedule_next()
        return

    var sector := rng.randi_range(0, 1)

    begin_change(sector)

    if rng.randf() < DOUBLE_CHANCE:

        begin_change(1 - sector)

    if not pending.is_empty():

        start(
            rng.randf_range(
                MIN_REPLACEMENT,
                MAX_REPLACEMENT
            )
        )

    else:

        schedule_next()


# ==============================================
# ONE-TIME DRONE PROXIMITY EVENT
# ==============================================

func check_drone_proximity() -> void:

    if proximity_used:
        return

    if not pending.is_empty():
        return

    if float(atmosphere.call("get_daylight")) >= 0.65:
        return

    var city := get_city()

    if city == null:
        return

    var drone := atmosphere.get_node_or_null(
        "../Drone"
    ) as Node3D

    if drone == null:
        return

    if not drone.is_visible_in_tree():
        return

    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return

    var third_person := atmosphere.get_node_or_null(
        "../Camera"
    )

    var fpv := drone.get_node_or_null(
        "FPVCamera"
    )

    # Only when using a drone camera.

    if camera != third_person and camera != fpv:
        return

    var nearest_distance := DRONE_TRIGGER_DISTANCE

    var nearest_sector := -1
    var nearest_pair := -1

    for sector in range(2):

        var meta_name := (
            "commercial_window_positions"
            if sector == 0
            else "residential_window_positions"
        )

        var positions: PackedVector3Array = (
            city.get_meta(
                meta_name,
                PackedVector3Array()
            )
        )

        var states := get_states(sector)

        var count := floori(
            float(positions.size()) / 2.0
        )

        for pair_id in range(count):

            var current := int(
                states.get(pair_id, 1)
            )

            if current < 0:
                continue

            var local_point := positions[
                pair_id * 2 + current
            ]

            if not local_point.is_finite():
                continue

            var point := city.to_global(
                local_point
            )

            var distance := (
                drone.global_position.distance_to(point)
            )

            if distance >= nearest_distance:
                continue

            if not camera.is_position_in_frustum(point):
                continue

            nearest_distance = distance
            nearest_sector = sector
            nearest_pair = pair_id

    if nearest_pair < 0:
        return

    proximity_used = true

    # Randomly leave dark or change window.

    var replace_after := rng.randf() < 0.50

    turn_off(
        nearest_sector,
        nearest_pair,
        replace_after
    )

    # Permanently remove proximity polling.

    proximity_timer.stop()
    proximity_timer.queue_free()

    print(
        "[WindowActivity] One-time drone event | Distance: ",
        nearest_distance
    )

    if not pending.is_empty():

        start(
            rng.randf_range(
                MIN_REPLACEMENT,
                MAX_REPLACEMENT
            )
        )

    else:

        schedule_next()
