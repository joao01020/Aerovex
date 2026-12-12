extends Node3D

enum Phase {
    NORTH_SOUTH_GREEN,
    NORTH_SOUTH_YELLOW,
    ALL_RED_TO_EAST_WEST,
    EAST_WEST_GREEN,
    EAST_WEST_YELLOW,
    ALL_RED_TO_NORTH_SOUTH
}

const GREEN_DURATION := 25.0
const YELLOW_DURATION := 3.0
const ALL_RED_DURATION := 2.0

const DURATIONS := [
    GREEN_DURATION,
    YELLOW_DURATION,
    ALL_RED_DURATION,
    GREEN_DURATION,
    YELLOW_DURATION,
    ALL_RED_DURATION
]

var phase: int = Phase.NORTH_SOUTH_GREEN
var elapsed: float = 0.0

var north_south: Array[Node3D] = []
var east_west: Array[Node3D] = []

var pedestrians_ns: Array[Node3D] = []
var pedestrians_ew: Array[Node3D] = []

var last_pedestrian_state: int = -1



func register_signal(signal_node: Node3D, axis: int) -> void:
    if axis == 0:
        north_south.append(signal_node)
    else:
        east_west.append(signal_node)

    apply_phase()


func _process(delta: float) -> void:
    elapsed += delta

    while elapsed >= DURATIONS[phase]:
        elapsed -= DURATIONS[phase]
        phase = (phase + 1) % DURATIONS.size()
        apply_phase()

    update_pedestrians()


func apply_phase() -> void:
    var ns_state := 0
    var ew_state := 0

    match phase:
        Phase.NORTH_SOUTH_GREEN:
            ns_state = 2
        Phase.NORTH_SOUTH_YELLOW:
            ns_state = 1
        Phase.EAST_WEST_GREEN:
            ew_state = 2
        Phase.EAST_WEST_YELLOW:
            ew_state = 1

    for signal_node in north_south:
        signal_node.set_signal(ns_state)

    for signal_node in east_west:
        signal_node.set_signal(ew_state)


func register_pedestrian(
    signal_node: Node3D,
    axis: int
) -> void:
    if axis == 0:
        pedestrians_ns.append(signal_node)
    else:
        pedestrians_ew.append(signal_node)

    last_pedestrian_state = -1
    update_pedestrians()


func update_pedestrians() -> void:
    var ns_walk := (
        phase == Phase.NORTH_SOUTH_GREEN
        and elapsed < GREEN_DURATION - 5.0
    )

    var ew_walk := (
        phase == Phase.EAST_WEST_GREEN
        and elapsed < GREEN_DURATION - 5.0
    )

    var ns_flashing := (
        phase == Phase.NORTH_SOUTH_YELLOW
        or (
            phase == Phase.NORTH_SOUTH_GREEN
            and not ns_walk
        )
    )

    var ew_flashing := (
        phase == Phase.EAST_WEST_YELLOW
        or (
            phase == Phase.EAST_WEST_GREEN
            and not ew_walk
        )
    )

    var blink := fmod(elapsed, 1.0) < 0.5

    var ns_red := not ns_flashing or blink
    var ew_red := not ew_flashing or blink

    var state := (
        int(ns_walk)
        + int(ew_walk) * 2
        + int(ns_red) * 4
        + int(ew_red) * 8
    )

    if state == last_pedestrian_state:
        return

    last_pedestrian_state = state

    for signal_node in pedestrians_ns:
        signal_node.set_signal(ns_walk, ns_red)

    for signal_node in pedestrians_ew:
        signal_node.set_signal(ew_walk, ew_red)
