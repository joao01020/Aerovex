extends Node3D
## Fictional neighborhood power state follows broken and repaired cable links.
## One existing timer; no per-frame processing. # cable_repair_v1
signal power_changed(power_available: bool)
signal house_power_changed(house_origin: Vector3, power_available: bool)

@export_range(1.0, 600.0, 1.0) var recovery_seconds: float = 45.0
@export_range(5.0, 150.0, 1.0) var repair_distance: float = 35.0
@export_range(0.1, 5.0, 0.1) var repair_retry_seconds: float = 1.0

var outage_active: bool = false
var affected_house_count: int = 0
var affected_window_count: int = 0
var _city: Node3D
var _grid: Node3D
var _timer: Timer
var _configured: bool = false
var _known_houses: Dictionary = {}
var _window_keys: Dictionary = {}
var _house_batches: Dictionary = {}
var _registered_batches: Dictionary = {}
var _houses_by_pole: Dictionary = {}
var _link_houses: Dictionary = {}
var _link_dark_pole: Dictionary = {}
var _house_causes: Dictionary = {}
var _pending_links: Dictionary = {}
var _scheduled_delay: float = 0.0
var _repair_pass_active: bool = false


func configure(city: Node3D, grid: Node3D, windows: Array[Transform3D], owners: Array[Vector3], profiles: Array[Color]) -> void:
    if _configured:
        return
    _configured = true
    _city = city
    _grid = grid
    # Link records are the primary mapping, not proximity to a nearby house.
    for id in range(grid.link_records.size()):
        var link: Dictionary = grid.link_records[id]
        var house = link.get("house")
        var pole_id: int = link["a"]
        if house == null or pole_id < 0:
            continue
        _known_houses[house] = true
        _house_batches[house] = []
        if not _houses_by_pole.has(pole_id):
            _houses_by_pole[pole_id] = []
        if not house in _houses_by_pole[pole_id]:
            _houses_by_pole[pole_id].append(house)

    for id in range(grid.link_records.size()):
        var link: Dictionary = grid.link_records[id]
        var house = link.get("house")
        if house != null and _known_houses.has(house):
            _link_houses[id] = [house]
            continue
        # Fictional feeder rule: main span with residential endpoints can
        # disconnect one feeder, favoring the destination when both have homes.
        if link["a"] >= 0 and link["b"] >= 0:
            var dark_pole: int = link["b"] if _houses_by_pole.has(link["b"]) else link["a"]
            if _houses_by_pole.has(dark_pole):
                _link_dark_pole[id] = dark_pole
                _link_houses[id] = _houses_by_pole[dark_pole].duplicate()

    if windows.size() == owners.size() and windows.size() == profiles.size():
        for i in range(windows.size()):
            var house := owners[i]
            if not _known_houses.has(house):
                continue
            _window_keys[position_key(windows[i].origin)] = {"house": house, "profile": profiles[i], "position": windows[i].origin}
    else:
        push_warning("[PowerOutage] Invalid window ownership; cable recovery remains enabled.")
    affected_house_count = _known_houses.size()
    affected_window_count = _window_keys.size()

    _timer = Timer.new()
    _timer.name = "PowerRecoveryTimer"
    _timer.one_shot = true
    _timer.timeout.connect(on_timer_expired)
    add_child(_timer)

    for child in city.get_children():
        register_city_child(child)
    city.child_entered_tree.connect(register_city_child)
    grid.link_broken.connect(on_link_broken)
    grid.link_repaired.connect(on_link_repaired)
    # Covers any fault created before the window batches were ready.
    for id in range(grid.link_records.size()):
        if grid.link_records[id]["broken"]:
            on_link_broken(id)
    print("[PowerOutage] Individually connected houses: ", affected_house_count, " | Windows: ", affected_window_count, " | repair distance: ", repair_distance)
    if not _known_houses.is_empty() and _window_keys.is_empty():
        push_warning("[PowerOutage] Connected houses have no matching window ownership.")


func position_key(point: Vector3) -> Vector3:
    return point.snapped(Vector3(0.01, 0.01, 0.01))


func register_city_child(child: Node) -> void:
    if child is MultiMeshInstance3D:
        register_batch(child)
    elif child.name == &"RegionalHLOD":
        for proxy in child.get_children():
            register_batch(proxy)
        if not child.child_entered_tree.is_connected(register_batch):
            child.child_entered_tree.connect(register_batch)


func register_batch(node: Node) -> void:
    if not is_instance_valid(node) or not node is MultiMeshInstance3D or not node.is_inside_tree():
        return
    var name_value := String(node.name)
    if not (name_value.begins_with("ResidentialWindowGlassBatch") or name_value.begins_with("ResidentialWindowSpillBatch")):
        return
    var visual := node as MultiMeshInstance3D
    var resource := visual.multimesh
    if resource == null or not resource.use_colors:
        return
    var id := resource.get_instance_id()
    if _registered_batches.has(id) and _registered_batches[id].get_ref() == resource:
        return
    var transforms: Array = visual.get_meta("source_transforms", [])
    var colors: Array = visual.get_meta("source_colors", [])
    var has_transforms := transforms.size() == resource.instance_count
    var has_colors := colors.size() == resource.instance_count
    var groups: Dictionary = {}
    var city_transform := _city.global_transform.affine_inverse() * visual.global_transform
    for index in range(resource.instance_count):
        var instance_transform: Transform3D = transforms[index] if has_transforms else resource.get_instance_transform(index)
        var local_position := city_transform * instance_transform.origin
        var record := find_window_record(local_position)
        if record.is_empty():
            continue
        var house: Vector3 = record["house"]
        if not groups.has(house):
            groups[house] = {"resource": weakref(resource), "indices": [], "originals": [], "colors": colors if has_colors else []}
        groups[house]["indices"].append(index)
        groups[house]["originals"].append(record["profile"])

    if groups.is_empty():
        return
    _registered_batches[id] = weakref(resource)
    for house in groups:
        var batch: Dictionary = groups[house]
        _house_batches[house].append(batch)
        if _house_causes.has(house):
            apply_batch(batch, false)


func find_window_record(point: Vector3) -> Dictionary:
    var key := position_key(point)
    if _window_keys.has(key):
        return _window_keys[key]
    # Fallback for quantization at a spatial chunk boundary only.
    var best: Dictionary = {}
    var nearest := 0.000625 # 2.5 cm squared.
    for x in range(-1, 2):
        for y in range(-1, 2):
            for z in range(-1, 2):
                var neighbor := position_key(key + Vector3(x, y, z) * 0.01)
                if not _window_keys.has(neighbor):
                    continue
                var candidate: Dictionary = _window_keys[neighbor]
                var distance := point.distance_squared_to(candidate["position"])
                if distance < nearest:
                    nearest = distance
                    best = candidate
    return best


func on_link_broken(link_id: int) -> void:
    if link_id < 0 or link_id >= _grid.link_records.size() or _pending_links.has(link_id):
        return
    sync_remaining()
    _pending_links[link_id] = recovery_seconds
    var dark_pole := int(_link_dark_pole.get(link_id, -1))
    if dark_pole >= 0:
        _grid.set_pole_outage_count(dark_pole, 1)
    for house in _link_houses.get(link_id, []):
        var already_off := _house_causes.has(house)
        if not already_off:
            _house_causes[house] = {}
        _house_causes[house][link_id] = true
        if not already_off:
            apply_house(house, false)
            house_power_changed.emit(house, false)
            print("[PowerOutage] House off: ", house)
    schedule_next()
    update_outage_status()


func on_link_repaired(link_id: int) -> void:
    if not _pending_links.has(link_id):
        return
    sync_remaining()
    _pending_links.erase(link_id)
    var dark_pole := int(_link_dark_pole.get(link_id, -1))
    if dark_pole >= 0:
        _grid.set_pole_outage_count(dark_pole, -1)
    for house in _link_houses.get(link_id, []):
        if not _house_causes.has(house):
            continue
        _house_causes[house].erase(link_id)
        if _house_causes[house].is_empty():
            _house_causes.erase(house)
            apply_house(house, true)
            house_power_changed.emit(house, true)
            print("[PowerOutage] House restored: ", house)
    # Direct repair events must not stop another outstanding link countdown.
    if not _repair_pass_active:
        schedule_next()
    update_outage_status()


func is_house_powered(house_origin: Vector3) -> bool:
    return not _house_causes.has(house_origin)


func sync_remaining() -> void:
    if _scheduled_delay <= 0.0:
        return
    var elapsed := clampf(_scheduled_delay - _timer.time_left, 0.0, _scheduled_delay)
    _timer.stop()
    _scheduled_delay = 0.0
    for id in _pending_links.keys():
        _pending_links[id] = maxf(0.0, float(_pending_links[id]) - elapsed)


func schedule_next() -> void:
    if _pending_links.is_empty():
        _scheduled_delay = 0.0
        _timer.stop()
        return
    var next := INF
    for duration in _pending_links.values():
        next = minf(next, float(duration))
    _scheduled_delay = maxf(next, 0.002)
    _timer.start(_scheduled_delay)


func distance_to_bounds(point: Vector3, bounds: AABB) -> float:
    var closest := point.clamp(bounds.position, bounds.end)
    return point.distance_to(closest)


func bounds_in_view(camera: Camera3D, bounds: AABB) -> bool:
    # Conservative frustum vs bounding box, not a raycast. The whole repaired
    # area must be safely outside the active view, including ground cable ends.
    var center := bounds.get_center()
    var half_size := bounds.size * 0.5
    for plane in camera.get_frustum():
        var extent := plane.normal.abs().dot(half_size)
        if plane.distance_to(center) > extent:
            return false
    return true


func can_repair_link(link_id: int) -> bool:
    if link_id < 0 or link_id >= _grid.link_records.size():
        return false
    if not _grid.link_records[link_id]["broken"]:
        return false
    var camera := get_viewport().get_camera_3d()
    # Do not restore invisibly by assuming an unknown view is safe.
    if not is_instance_valid(camera):
        return false
    if actor_overlaps_link(link_id):
        return false
    var bounds: AABB = _grid.get_repair_bounds(link_id)
    # The active camera is the actual view, including FPV and chase camera.
    if distance_to_bounds(camera.global_position, bounds) >= repair_distance:
        return true
    return not bounds_in_view(camera, bounds)


func actor_overlaps_link(link_id: int) -> bool:
    var scene := get_tree().current_scene
    if scene == null:
        return false
    var record: Dictionary = _grid.link_records[link_id]
    # The actual player and drone are direct siblings of ControlManager.
    for node_path in ["Player", "Drone"]:
        var actor := scene.get_node_or_null(node_path) as Node3D
        if not is_instance_valid(actor):
            continue
        if node_path == "Drone" and actor.has_method("is_stored") and bool(actor.call("is_stored")):
            continue
        var point := _grid.to_local(actor.global_position)
        for cable in record["cables"]:
            var previous: Vector3 = cable["start"]
            for i in range(1, 5):
                var next: Vector3 = _grid.cable_point(cable, float(i) / 4.0)
                var closest := Geometry3D.get_closest_point_to_segment(point, previous, next)
                if point.distance_squared_to(closest) < 2.25:
                    return true
                previous = next
    return false


func on_timer_expired() -> void:
    if _repair_pass_active:
        return
    _repair_pass_active = true
    sync_remaining()
    for id in _pending_links.keys():
        if float(_pending_links[id]) > 0.002:
            continue
        if not can_repair_link(int(id)) or not _grid.repair_link(int(id)):
            _pending_links[id] = repair_retry_seconds
    _repair_pass_active = false
    schedule_next()
    update_outage_status()


func update_outage_status() -> void:
    var active := not _house_causes.is_empty()
    if active == outage_active:
        return
    outage_active = active
    power_changed.emit(not active)


func apply_house(house: Vector3, power_available: bool) -> void:
    # Refresh registration at a real outage transition only; late HLOD batches
    # or replaced multimeshes must use the same canonical lighting profile.
    for child in _city.get_children():
        register_city_child(child)
    var batches: Array = _house_batches.get(house, [])
    var current: Array = []
    for batch in batches:
        if not is_instance_valid(batch["resource"].get_ref()):
            continue
        apply_batch(batch, power_available)
        current.append(batch)
    _house_batches[house] = current
    if not power_available and current.is_empty():
        push_warning("[PowerOutage] No active window batch registered for house %s" % house)


func apply_batch(batch: Dictionary, power_available: bool) -> void:
    var resource = batch["resource"].get_ref() as MultiMesh
    if not is_instance_valid(resource):
        return
    var colors: Array = batch["colors"]
    var indices: Array = batch["indices"]
    var originals: Array = batch["originals"]
    for i in range(indices.size()):
        var index: int = indices[i]
        var color: Color = originals[i]
        if not power_available:
            color.a = 0.0
        if index < resource.instance_count:
            resource.set_instance_color(index, color)
        if index < colors.size():
            colors[index] = color


func restore_power() -> void:
    # Compatibility entry point: cannot bypass the repair deadline or view.
    if _configured:
        on_timer_expired()
