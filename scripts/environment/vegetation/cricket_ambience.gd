extends Node3D

const CRICKET = preload("res://assets/audio/environment/cricket_cri_cri.wav")
const PLAZA: Array[Vector3] = [
    Vector3(-9.5, 0.32, -8.0),
    Vector3(9.5, 0.32, -3.0),
    Vector3(-10.0, 0.32, 9.5)
]
const MAX_EXTRA := 10
const MAX_PLAYING := 4
const HEARING_DISTANCE := 18.0
const START_DISTANCE := 16.0
const STOP_DISTANCE := 20.0
const MIN_SPACING := 10.0

var rng := RandomNumberGenerator.new()
var emitters: Array[AudioStreamPlayer3D] = []
var next_call: Dictionary = {}
var scanned_grass := false

# CRICKET_DISTURBANCE_V1
const DISTURBANCE_DISTANCE := 2.2
const RECOVERY_DISTANCE := 3.8

var disturbed: Dictionary = {}


func _ready() -> void:
    var args := OS.get_cmdline_user_args()
    if "--disable-cricket-ambience" in args or "--benchmark-auto" in args:
        return
    if DisplayServer.get_name() == "headless" and "--test-cricket-ambience" not in args:
        return
    rng.randomize()
    for point in PLAZA:
        add_emitter(point, "Plaza")
    var timer := Timer.new()
    timer.name = "CricketScheduler"
    timer.wait_time = 0.4
    timer.timeout.connect(update_audio)
    add_child(timer)
    timer.start()
    discover_vegetation.call_deferred()
    print("[Crickets] Plaza emitters: ", emitters.size())

func discover_vegetation() -> void:
    # Incremental startup may generate grass after the world enters the tree.
    for attempt in range(12):
        await get_tree().create_timer(3.0).timeout
        if not is_inside_tree():
            return
        var world := get_parent()
        var patches: Array[MultiMeshInstance3D] = []
        for node in world.find_children("*", "MultiMeshInstance3D", true, false):
            var visual := node as MultiMeshInstance3D
            if visual.multimesh == null:
                continue
            var label := str(visual.get_path()).to_lower()
            var ancestor: Node = visual
            for depth in range(3):
                if ancestor == null:
                    break
                var script_resource: Script = ancestor.get_script() as Script
                if script_resource != null:
                    label += " " + script_resource.resource_path.to_lower()
                ancestor = ancestor.get_parent()
            if "grass" in label or "grama" in label:
                patches.append(visual)
        if not patches.is_empty():
            var placed := 0
            # Random sampling of grass instance positions, not roads or buildings.
            for sample in range(100):
                if placed >= MAX_EXTRA:
                    break
                var patch := patches[rng.randi_range(0, patches.size() - 1)]
                var multimesh := patch.multimesh
                if multimesh.transform_format != MultiMesh.TRANSFORM_3D:
                    continue
                var count := multimesh.instance_count
                if multimesh.visible_instance_count >= 0:
                    count = mini(count, multimesh.visible_instance_count)
                if count <= 0:
                    continue
                var index := rng.randi_range(0, count - 1)
                var local_position := multimesh.get_instance_transform(index).origin
                var point := patch.to_global(local_position) + Vector3.UP * 0.15
                if add_emitter(point, "Grass"):
                    placed += 1
            if placed > 0:
                scanned_grass = true
                print("[Crickets] Grass emitters: ", placed)
                break
    # If no grass batches were detected, use real registered tree positions.
    # Do not scatter sources blindly inside buildings or roads.
    if not scanned_grass:
        var tree_candidates: Array[Node] = get_tree().get_nodes_in_group("street_litter_tree")
        var placed := 0
        while not tree_candidates.is_empty() and placed < MAX_EXTRA:
            var index := rng.randi_range(0, tree_candidates.size() - 1)
            var candidate := tree_candidates[index] as Node3D
            tree_candidates.remove_at(index)
            if is_instance_valid(candidate) and add_emitter(candidate.global_position + Vector3.UP * 0.15, "Tree"):
                placed += 1
        print("[Crickets] Grass batches unavailable; tree fallback: ", placed)
    print("[Crickets] Total emitters: ", emitters.size(), " | Simultaneous limit: ", MAX_PLAYING)

func add_emitter(world_point: Vector3, kind: String) -> bool:
    for existing in emitters:
        if existing.global_position.distance_squared_to(world_point) < MIN_SPACING * MIN_SPACING:
            return false
    var emitter := AudioStreamPlayer3D.new()
    emitter.name = "Cricket_%s_%02d" % [kind, emitters.size()]
    emitter.stream = CRICKET
    emitter.volume_db = -12.0 + rng.randf_range(-2.0, 1.0)
    emitter.unit_size = 3.0
    emitter.max_distance = HEARING_DISTANCE
    emitter.max_polyphony = 1
    emitter.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
    emitter.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
    add_child(emitter)
    emitter.global_position = world_point
    emitters.append(emitter)
    next_call[emitter] = now_seconds() + rng.randf_range(0.5, 8.0)
    if "--profile-crickets" in OS.get_cmdline_user_args():
        print("[Crickets] ", emitter.name, " | ", world_point)
    return true

func now_seconds() -> float:
    return float(Time.get_ticks_msec()) * 0.001

func disturbance_distance(point: Vector3) -> float:
    var nearest := INF

    var player := get_parent().get_node_or_null(
        "Player"
    ) as Node3D

    if is_instance_valid(player):
        nearest = player.global_position.distance_to(point)

    var drone := get_parent().get_node_or_null(
        "Drone"
    ) as Node3D

    if is_instance_valid(drone):
        if drone.has_method("is_flying"):
            if bool(drone.call("is_flying")):
                nearest = minf(
                    nearest,
                    drone.global_position.distance_to(point)
                )

    return nearest


func update_audio() -> void:
    var camera := get_viewport().get_camera_3d()
    if not is_instance_valid(camera):
        return
    var listener := camera.global_position
    var t := now_seconds()
    var active := 0
    var nearby: Array[AudioStreamPlayer3D] = []
    for emitter in emitters:
        var threat := disturbance_distance(
            emitter.global_position
        )

        if threat <= DISTURBANCE_DISTANCE:
            if emitter.playing:
                emitter.stop()

            disturbed[emitter] = true
            continue

        if disturbed.get(emitter, false):
            if threat < RECOVERY_DISTANCE:
                continue

            disturbed.erase(emitter)

            next_call[emitter] = (
                t + rng.randf_range(4.0, 9.0)
            )

            continue

        var distance := listener.distance_to(emitter.global_position)
        if emitter.playing and distance >= STOP_DISTANCE:
            emitter.stop()
            next_call[emitter] = t + rng.randf_range(1.0, 5.0)
        if emitter.playing:
            active += 1
        elif distance <= START_DISTANCE and t >= float(next_call[emitter]):
            nearby.append(emitter)
    nearby.sort_custom(func(a: AudioStreamPlayer3D, b: AudioStreamPlayer3D) -> bool:
        return a.global_position.distance_squared_to(listener) < b.global_position.distance_squared_to(listener)
    )
    for emitter in nearby:
        if active >= MAX_PLAYING:
            break
        emitter.pitch_scale = rng.randf_range(0.94, 1.06)
        emitter.play()
        next_call[emitter] = t + CRICKET.get_length() / emitter.pitch_scale + rng.randf_range(2.0, 9.0)
        active += 1
