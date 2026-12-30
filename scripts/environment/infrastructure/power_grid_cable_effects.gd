extends RefCounted
## Event-only cable deformation, settled broken wire meshes and short spark bursts.

const SAG_STEPS: int = 10 # cable_pull_only_v1 # cable_repair_v1
const SAG_SEGMENTS: int = 12
const GROUND_STEP: float = 0.55
const MAX_GROUND_STEPS: int = 24
const MAX_SPARK_POLES: int = 4
const SPARK_BURSTS: int = 7
const SPARK_INTERVAL: float = 0.8

var _spark_entries: Dictionary = {}
var _spark_timer: Timer
var _spark_mesh: BoxMesh
var _ray := PhysicsRayQueryParameters3D.new()
var _ray_exclude: Array[RID] = []


func extra_sag(cable: Dictionary) -> float:
    var start: Vector3 = cable["start"]
    var end: Vector3 = cable["end"]
    return clampf(start.distance_to(end) * 0.18, 0.45, 1.8)


func sag_point(cable: Dictionary, t: float, level: int) -> Vector3:
    var start: Vector3 = cable["start"]
    var end: Vector3 = cable["end"]
    var sag := float(cable["sag"]) + extra_sag(cable) * (float(level) / SAG_STEPS)
    return start.lerp(end, t) - Vector3.UP * (4.0 * sag * t * (1.0 - t))


func sway(grid: Node3D, record: Dictionary, speed: float, collision_segments: int, break_speed: float) -> void:
    var previous: Tween = record["tween"]
    if previous != null and previous.is_running():
        return
    if not record.has("sag_meshes"):
        record["sag_meshes"] = {0: record.get("rest_mesh", record["visual"].mesh)}
        record["sag_level"] = 0
    var peak := roundi(lerpf(4.0, float(SAG_STEPS), clampf((speed - 2.0) / maxf(break_speed - 2.0, 0.1), 0.0, 1.0)))
    var tween := grid.create_tween()
    record["tween"] = tween
    var apply := func(value: float):
        apply_sag(record, roundi(value), collision_segments)
    tween.tween_method(apply, 0.0, float(peak), 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    tween.tween_method(apply, float(peak), 0.0, 0.58).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func apply_sag(record: Dictionary, level: int, collision_segments: int) -> void:
    if record["broken"] or level == int(record["sag_level"]):
        return
    level = clampi(level, 0, SAG_STEPS)
    var cache: Dictionary = record["sag_meshes"]
    if not cache.has(level):
        var tool := SurfaceTool.new()
        tool.begin(Mesh.PRIMITIVE_TRIANGLES)
        for cable in record["cables"]:
            for i in range(SAG_SEGMENTS):
                var a := sag_point(cable, float(i) / SAG_SEGMENTS, level)
                var b := sag_point(cable, float(i + 1) / SAG_SEGMENTS, level)
                append_segment(tool, a, b, float(cable["radius"]))
        cache[level] = tool.commit()
    var visual: MeshInstance3D = record["visual"]
    visual.mesh = cache[level]
    record["sag_level"] = level
    # Sync the existing capsule colliders only when the cached sag stage changes.
    var body: StaticBody3D = record["body"]
    var index := 0
    for cable in record["cables"]:
        for i in range(collision_segments):
            var a := sag_point(cable, float(i) / collision_segments, level)
            var b := sag_point(cable, float(i + 1) / collision_segments, level)
            if index >= body.get_child_count():
                return
            var collider := body.get_child(index) as CollisionShape3D
            index += 1
            if collider == null or not collider.shape is CapsuleShape3D:
                continue
            var direction := b - a
            if direction.length_squared() < 0.000001:
                continue
            var capsule := collider.shape as CapsuleShape3D
            capsule.height = direction.length() + capsule.radius * 2.0
            collider.transform = Transform3D(Basis(Quaternion(Vector3.UP, direction.normalized())), (a + b) * 0.5)


const PULL_STEPS: int = 20


func begin_pull(grid: Node3D, record: Dictionary, world_contact: Vector3, world_motion: Vector3) -> void:
    var point := grid.to_local(world_contact)
    var best_distance := INF
    var center := 0.5
    var chord := Vector3.FORWARD
    for cable in record["cables"]:
        var a: Vector3 = cable["start"]
        var b: Vector3 = cable["end"]
        var span := b - a
        if span.length_squared() < 0.001:
            continue
        var t := clampf((point - a).dot(span) / span.length_squared(), 0.0, 1.0)
        var distance := point.distance_squared_to(sag_point(cable, t, 0))
        if distance < best_distance:
            best_distance = distance
            center = clampf(t, 0.12, 0.88)
            chord = span.normalized()
    var direction := grid.global_transform.basis.inverse() * world_motion
    # A cable bends transversely; both endpoints always remain anchored.
    direction -= chord * direction.dot(chord)
    if direction.length_squared() < 0.01:
        direction = Vector3.DOWN - chord * Vector3.DOWN.dot(chord)
        if direction.length_squared() < 0.01:
            direction = Vector3.RIGHT
    record["pull_axis"] = direction.normalized()
    record["pull_center"] = center
    record["pull_active"] = true
    record["pull_tension"] = clampf(float(record.get("pull_tension", 0.0)), 0.0, 0.85)
    record["pull_level"] = -1
    record["sag_level"] = 0


func pull_point(cable: Dictionary, t: float, record: Dictionary, level: int) -> Vector3:
    var center: float = record.get("pull_center", 0.5)
    var segment_ratio := t / center if t <= center else (1.0 - t) / (1.0 - center)
    var weight := sin(clampf(segment_ratio, 0.0, 1.0) * PI * 0.5)
    var axis: Vector3 = record.get("pull_axis", Vector3.DOWN)
    return sag_point(cable, t, 0) + axis * (extra_sag(cable) * float(level) / PULL_STEPS * weight)


func apply_pull(record: Dictionary, tension: float, collision_segments: int) -> void:
    if record["broken"]:
        return
    var level := clampi(roundi(tension * PULL_STEPS), 0, PULL_STEPS)
    if level == int(record.get("pull_level", -1)):
        return
    var visual: MeshInstance3D = record["visual"]
    if level == 0:
        visual.mesh = record["rest_mesh"]
    else:
        var tool := SurfaceTool.new()
        tool.begin(Mesh.PRIMITIVE_TRIANGLES)
        for cable in record["cables"]:
            for i in range(SAG_SEGMENTS):
                var a := pull_point(cable, float(i) / SAG_SEGMENTS, record, level)
                var b := pull_point(cable, float(i + 1) / SAG_SEGMENTS, record, level)
                append_segment(tool, a, b, float(cable["radius"]))
        visual.mesh = tool.commit()
    record["pull_level"] = level

    var body: StaticBody3D = record["body"]
    var index := 0
    for cable in record["cables"]:
        for i in range(collision_segments):
            if index >= body.get_child_count():
                return
            var collider := body.get_child(index) as CollisionShape3D
            index += 1
            if collider == null or not collider.shape is CapsuleShape3D:
                continue
            var a := pull_point(cable, float(i) / collision_segments, record, level)
            var b := pull_point(cable, float(i + 1) / collision_segments, record, level)
            var delta := b - a
            if delta.length_squared() < 0.000001:
                continue
            var shape := collider.shape as CapsuleShape3D
            shape.height = delta.length() + shape.radius * 2.0
            collider.transform = Transform3D(Basis(Quaternion(Vector3.UP, delta.normalized())), (a + b) * 0.5)


func release_pull(grid: Node3D, record: Dictionary, collision_segments: int) -> void:
    record["pull_active"] = false
    var tension: float = record.get("pull_tension", 0.0)
    var old_tween: Tween = record["tween"]
    if old_tween != null and old_tween.is_running():
        old_tween.kill()
    var tween := grid.create_tween()
    record["tween"] = tween
    var apply := func(value: float):
        record["pull_tension"] = value
        apply_pull(record, value, collision_segments)
    tween.tween_method(apply, tension, 0.0, 0.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    tween.tween_callback(func():
        record["pull_tension"] = 0.0
        apply_pull(record, 0.0, collision_segments)
    )


func endpoint_in_grid(grid: Node3D, record: Dictionary, cable: Dictionary, side: int) -> Vector3:
    var endpoint: Vector3 = cable["start"] if side == 0 else cable["end"]
    var pole_id: int = record["a"] if side == 0 else record["b"]
    if pole_id < 0:
        return endpoint
    var base: Vector3 = record["pole_a"] if side == 0 else record["pole_b"]
    var pole: Node3D = grid.pole_records[pole_id]["root"]
    return grid.to_local(pole.to_global(endpoint - base))


func half_length(cable: Dictionary, side: int) -> float:
    var length := 0.0
    var prev := sag_point(cable, 0.0 if side == 0 else 1.0, 0)
    for i in range(1, 9):
        var t := float(i) / 16.0
        if side == 1:
            t = 1.0 - t
        var p := sag_point(cable, t, 0)
        length += prev.distance_to(p)
        prev = p
    return length


func refresh_settled(grid: Node3D, record: Dictionary) -> void:
    if not record["broken"]:
        return
    if not is_instance_valid(grid) or not grid.is_inside_tree():
        return
    _ray_exclude.clear()
    for link in grid.link_records:
        var body = link.get("body")
        if is_instance_valid(body):
            _ray_exclude.append(body.get_rid())
    for pole in grid.pole_records:
        var body = pole.get("body")
        if is_instance_valid(body):
            _ray_exclude.append(body.get_rid())
    _ray.collision_mask = 1
    _ray.collide_with_areas = false
    _ray.collide_with_bodies = true
    _ray.hit_from_inside = false

    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    var all_paths: Array[PackedVector3Array] = []
    var segments := 0
    var complete_sides: Array[bool] = [true, true]
    for cable_index in range(record["cables"].size()):
        var cable: Dictionary = record["cables"][cable_index]
        for side in range(2):
            var start := endpoint_in_grid(grid, record, cable, side)
            var direction := sag_point(cable, 0.5, 0) - start
            direction.y = 0.0
            if direction.length_squared() < 0.001:
                direction = cable["end"] - cable["start"]
                direction.y = 0.0
                if side == 1:
                    direction = -direction
            if direction.length_squared() < 0.001:
                direction = Vector3.RIGHT
            direction = direction.normalized()
            # A slightly thicker broken wire is easier to see on dark terrain.
            var radius := maxf(float(cable["radius"]) * 1.25, 0.022)
            var points := loose_path(grid, start, direction, half_length(cable, side), radius, float(cable_index) * 1.7 + side)
            all_paths.append(points)
            if points.size() < 2:
                complete_sides[side] = false
            for i in range(1, points.size()):
                if points[i].distance_squared_to(points[i - 1]) > 0.000001:
                    append_segment(tool, points[i - 1], points[i], radius)
                    segments += 1
    if segments == 0:
        return
    var visual = record.get("settled_wire")
    if not is_instance_valid(visual):
        visual = MeshInstance3D.new()
        visual.name = "SettledBrokenWires"
        visual.material_override = grid.cable_material
        visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        record["root"].add_child(visual)
        record["settled_wire"] = visual
    visual.mesh = tool.commit()
    visual.set_meta("wire_paths", all_paths)
    record.erase("repair_bounds")
    visual.show()
    var stubs: Array = record.get("loose_stubs", [])
    for i in range(stubs.size()):
        if is_instance_valid(stubs[i]):
            stubs[i].visible = not complete_sides[mini(i, 1)]


func static_ray(grid: Node3D, from: Vector3, to: Vector3) -> Dictionary:
    if from.distance_squared_to(to) < 0.000001:
        return {}
    var space := grid.get_world_3d().direct_space_state
    var exclude := _ray_exclude.duplicate()
    _ray.from = grid.to_global(from)
    _ray.to = grid.to_global(to)
    # Skip dynamic actors without treating them as permanent support.
    for i in range(4):
        _ray.exclude = exclude
        var hit := space.intersect_ray(_ray)
        if hit.is_empty():
            return {}
        if hit.get("collider") is StaticBody3D:
            hit["position"] = grid.to_local(hit["position"])
            return hit
        exclude.append(hit["rid"])
    return {}


func surface_at(grid: Node3D, point: Vector3, start_height: float, radius: float) -> Vector3:
    var top := Vector3(point.x, maxf(start_height + 1.0, 10.0), point.z)
    var bottom := Vector3(point.x, -4.0, point.z)
    var hit := static_ray(grid, top, bottom)
    var y := 0.0
    if not hit.is_empty():
        y = hit["position"].y
    return Vector3(point.x, y + radius + 0.025, point.z)


func append_clear(grid: Node3D, points: PackedVector3Array, next: Vector3, radius: float) -> bool:
    var prev := points[points.size() - 1]
    var delta := next - prev
    if delta.length_squared() < 0.000001:
        return true
    var hit := static_ray(grid, prev, next)
    if not hit.is_empty():
        var stop: Vector3 = hit["position"] - delta.normalized() * (radius + 0.015)
        if (stop - prev).dot(delta) > 0.0:
            points.append(stop)
        return false
    points.append(next)
    return true


func loose_path(grid: Node3D, start: Vector3, direction: Vector3, length: float, radius: float, phase: float) -> PackedVector3Array:
    var points := PackedVector3Array([start])
    var landing := surface_at(grid, start + direction * minf(1.15, length * 0.18), start.y, radius)
    # Try clear lower surfaces around the anchor if the first route hits a wall
    # or roof. All queries happen only when breaking a link, never on a timer.
    var down_direction := direction
    var best_y := INF
    var best_path := PackedVector3Array()
    for turn in [0.0, PI * 0.5, -PI * 0.5, PI]:
        var alternative := direction.rotated(Vector3.UP, turn)
        var candidate := landing if is_zero_approx(turn) else surface_at(grid, start + alternative * minf(1.15, maxf(0.38, length * 0.18)), start.y, radius)
        if candidate.y > start.y + 0.05 or candidate.y >= best_y - 0.02:
            continue
        var trial := PackedVector3Array([start])
        var lateral := Vector3.UP.cross(alternative).normalized()
        var clear := true
        for i in range(1, 7):
            var t := float(i) / 6.0
            var next := start.lerp(candidate, t)
            next += lateral * sin(t * PI) * minf(0.18, length * 0.025)
            if not append_clear(grid, trial, next, radius):
                clear = false
                break
        if clear:
            best_y = candidate.y
            best_path = trial
            down_direction = alternative
            # Prefer the original direction on ordinary open, flat ground.
            if candidate.y <= 0.15:
                break
    if best_path.is_empty():
        # Keep a short clipped stub rather than crossing solid scenery.
        append_clear(grid, points, start + direction * 0.22 - Vector3.UP * minf(0.8, length * 0.7), radius)
        return points
    points = best_path
    direction = down_direction
    var side := Vector3.UP.cross(direction).normalized()
    var used := 0.0
    for i in range(1, points.size()):
        used += points[i - 1].distance_to(points[i])
    # Stylized slack for the game: even short spans reach the ground and
    # leave a small loose tail. Original intact cable dimensions never change.
    length = maxf(length, used + 0.85)
    var ground_start := points[points.size() - 1]
    var travelled := 0.0
    for i in range(MAX_GROUND_STEPS):
        var remaining := length - used
        if remaining < 0.06:
            break
        travelled += minf(GROUND_STEP, remaining * 0.88)
        var candidate := ground_start + direction * travelled
        candidate += side * (sin(travelled * 1.45 + phase) - sin(phase)) * 0.28
        var next := surface_at(grid, candidate, start.y, radius)
        var prev := points[points.size() - 1]
        # Avoid jumping from ground to the roof of a house.
        if absf(next.y - prev.y) > 0.60:
            break
        var dist := prev.distance_to(next)
        if dist > remaining:
            next = prev.lerp(next, remaining / maxf(dist, 0.001))
            dist = remaining
        if not append_clear(grid, points, next, radius):
            break
        used += dist
    return points


func append_segment(tool: SurfaceTool, a: Vector3, b: Vector3, radius: float) -> void:
    var direction := (b - a).normalized()
    if direction.length_squared() < 0.001:
        return
    var reference := Vector3.RIGHT if absf(direction.dot(Vector3.UP)) > 0.95 else Vector3.UP
    var u := direction.cross(reference).normalized()
    var v := direction.cross(u).normalized()
    for side in range(4):
        var a0 := TAU * float(side) / 4.0
        var a1 := TAU * float(side + 1) / 4.0
        var n0 := u * cos(a0) + v * sin(a0)
        var n1 := u * cos(a1) + v * sin(a1)
        vertex(tool, a + n0 * radius, n0)
        vertex(tool, b + n0 * radius, n0)
        vertex(tool, a + n1 * radius, n1)
        vertex(tool, a + n1 * radius, n1)
        vertex(tool, b + n0 * radius, n0)
        vertex(tool, b + n1 * radius, n1)


func vertex(tool: SurfaceTool, point: Vector3, normal: Vector3) -> void:
    tool.set_normal(normal)
    tool.add_vertex(point)


func register_sparks(grid: Node3D, record: Dictionary) -> void:
    if record["cables"].is_empty():
        return
    for side in range(2):
        var base = record["pole_a"] if side == 0 else record["pole_b"]
        if base == null:
            continue # Residential meter is not a pole.
        var pole_id: int = record["a"] if side == 0 else record["b"]
        if pole_id >= 0 and not grid.is_pole_energized(pole_id):
            continue
        if _spark_entries.has(base):
            _spark_entries[base]["links"][int(record["id"])] = true
            _spark_entries[base]["left"] = SPARK_BURSTS
            continue
        if _spark_entries.size() >= MAX_SPARK_POLES:
            continue
        var cable: Dictionary = record["cables"][0]
        var position_value: Vector3 = cable["start"] if side == 0 else cable["end"]
        var emitter := make_spark_emitter(grid)
        emitter.position = position_value
        _spark_entries[base] = {"pole_id": pole_id, "left": SPARK_BURSTS, "emitter": emitter, "links": {int(record["id"]): true}}
    if _spark_entries.is_empty():
        return
    if not is_instance_valid(_spark_timer):
        _spark_timer = Timer.new()
        _spark_timer.name = "StandingPoleSparkTimer"
        _spark_timer.one_shot = true
        grid.add_child(_spark_timer)
        _spark_timer.timeout.connect(func(): spark_tick(grid))
    if _spark_timer.is_stopped():
        spark_tick(grid)


func make_spark_emitter(grid: Node3D) -> CPUParticles3D:
    if _spark_mesh == null:
        _spark_mesh = BoxMesh.new()
        _spark_mesh.size = Vector3(0.018, 0.018, 0.065)
        var material := StandardMaterial3D.new()
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        material.albedo_color = Color("#ffe1a2")
        material.emission_enabled = true
        material.emission = Color("#ffad35")
        material.emission_energy_multiplier = 2.5
        _spark_mesh.material = material
    var emitter := CPUParticles3D.new()
    emitter.name = "StandingPoleSparks"
    emitter.emitting = false
    emitter.amount = 6
    emitter.one_shot = true
    emitter.explosiveness = 1.0
    emitter.lifetime = 0.28
    emitter.direction = Vector3.DOWN
    emitter.spread = 65.0
    emitter.gravity = Vector3(0, -5.0, 0)
    emitter.initial_velocity_min = 0.8
    emitter.initial_velocity_max = 2.5
    emitter.scale_amount_min = 0.45
    emitter.scale_amount_max = 1.0
    emitter.mesh = _spark_mesh
    emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    grid.add_child(emitter, true)
    return emitter


func remove_spark(base: Vector3) -> void:
    var emitter = _spark_entries[base]["emitter"]
    if is_instance_valid(emitter):
        emitter.emitting = false
        emitter.queue_free()
    _spark_entries.erase(base)
    if _spark_entries.is_empty() and is_instance_valid(_spark_timer):
        _spark_timer.stop()


func remove_link_sparks(link_id: int) -> void:
    for base in _spark_entries.keys():
        var links: Dictionary = _spark_entries[base]["links"]
        links.erase(link_id)
        if links.is_empty():
            remove_spark(base)


func spark_tick(grid: Node3D) -> void:
    for base in _spark_entries.keys():
        var entry: Dictionary = _spark_entries[base]
        var pole_id: int = entry["pole_id"]
        if int(entry["left"]) <= 0 or (pole_id >= 0 and not grid.is_pole_energized(pole_id)):
            remove_spark(base)
            continue
        var emitter: CPUParticles3D = entry["emitter"]
        if not is_instance_valid(emitter):
            remove_spark(base)
            continue
        emitter.restart()
        emitter.emitting = true
        entry["left"] = int(entry["left"]) - 1
    if not _spark_entries.is_empty():
        _spark_timer.start(SPARK_INTERVAL)
