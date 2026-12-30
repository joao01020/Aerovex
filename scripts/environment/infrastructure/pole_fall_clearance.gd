extends RefCounted
## Conservative angular sweep for static obstacles, evaluated only on collapse.
## The existing tween remains responsible for the visual animation.

const STEP_DEGREES: float = 4.0
const MIN_STEP_DEGREES: float = 0.25
const MAX_RESULTS: int = 32
const CLEARANCE: float = 0.005

var _space: PhysicsDirectSpaceState3D
var _origin: Transform3D
var _axis: Vector3
var _mask: int
var _exclude: Array[RID] = []
var _shaft_center: Vector3
var _shaft_radius: float
var _shaft_height: float
var _shaft_extent: float
var _head_bounds: AABB
var _has_head: bool = false
var _head_extent: float
var _query := PhysicsShapeQueryParameters3D.new()
var _shaft := CylinderShape3D.new()
var _shaft_envelopes: Dictionary = {}
var _sweep_basis: Basis
var _head := BoxShape3D.new()
var query_count: int = 0


func safe_angle(pole_root: Node3D, body: StaticBody3D, axis: Vector3, requested: float, cables: Array[Dictionary]) -> float:
    _space = pole_root.get_world_3d().direct_space_state
    _origin = pole_root.global_transform
    _axis = axis
    _sweep_basis = Basis(axis.cross(Vector3.UP).normalized(), Vector3.UP, -axis)
    _shaft_envelopes.clear()
    _mask = body.collision_mask
    _exclude.clear()
    _exclude.append(body.get_rid())
    # Cables are decorative/breakable: they must not support a falling pole.
    for link in cables:
        var cable = link.get("body")
        if is_instance_valid(cable):
            _exclude.append(cable.get_rid())

    # Read the actual shaft collider; its geometry is already generated.
    var found := false
    for child in body.get_children():
        if child is CollisionShape3D and child.shape is CylinderShape3D:
            var collider := child as CollisionShape3D
            var cylinder := collider.shape as CylinderShape3D
            _shaft_center = pole_root.to_local(collider.global_position)
            _shaft_radius = cylinder.radius
            _shaft_height = cylinder.height
            _shaft_extent = _shaft_center.length() + sqrt(pow(_shaft_height * 0.5, 2) + pow(_shaft_radius, 2))
            found = true
            break
    if not found or _space == null:
        push_warning("[PoleClearance] Missing shaft collider or physics space.")
        return 0.0

    # Crossbar, insulators and the short attached broken cable ends.
    _has_head = false
    for child in pole_root.get_children():
        if not child is MeshInstance3D or child == body.get_parent():
            continue
        var visual := child as MeshInstance3D
        if visual.mesh == null:
            continue
        var bounds := visual.transform * visual.get_aabb()
        _head_bounds = _head_bounds.merge(bounds) if _has_head else bounds
        _has_head = true
    if _has_head:
        # The farthest corner need not be one of the two opposite corners.
        _head_extent = _head_bounds.get_center().length() + _head_bounds.size.length() * 0.5

    _query.collision_mask = _mask
    _query.exclude = _exclude
    _query.collide_with_bodies = true
    _query.collide_with_areas = false
    _query.margin = 0.0
    query_count = 0
    var angle := 0.0
    while angle < requested - 0.00001:
        var end := minf(angle + deg_to_rad(STEP_DEGREES), requested)
        var allowed := sweep_interval(angle, end)
        if allowed < end - 0.00001:
            return allowed
        angle = end
    return requested


func sweep_interval(start: float, end: float) -> float:
    # Midpoint plus a conservative expansion encloses the whole arc.
    # If it hits, refine only that interval to avoid needless gaps.
    if not interval_blocked(start, end):
        return end
    if end - start <= deg_to_rad(MIN_STEP_DEGREES) + 0.00001:
        return start
    var middle := (start + end) * 0.5
    var left := sweep_interval(start, middle)
    if left < middle - 0.00001:
        return left
    return sweep_interval(middle, end)


func interval_blocked(start: float, end: float) -> bool:
    var pose := _origin * Transform3D(Basis(_axis, (start + end) * 0.5), Vector3.ZERO)
    var ratio := 2.0 * sin((end - start) * 0.25)

    # Do not just check the end pose: thin walls can lie between poses.
    if absf(_shaft_center.x) < 0.001 and absf(_shaft_center.z) < 0.001 and _shaft_center.y >= _shaft_height * 0.5 - 0.001:
        _query.shape = shaft_envelope(end - start)
        _query.transform = pose * Transform3D(_sweep_basis, Vector3.ZERO)
    else:
        # Safe fallback if the shaft geometry is changed to an offset cylinder.
        var shaft_pad := _shaft_extent * ratio + CLEARANCE
        _shaft.radius = _shaft_radius + shaft_pad
        _shaft.height = _shaft_height + shaft_pad * 2.0
        _query.shape = _shaft
        _query.transform = pose * Transform3D(Basis.IDENTITY, _shaft_center)
    if has_static_obstacle():
        return true

    if _has_head:
        var pad := _head_extent * ratio + CLEARANCE
        _head.size = _head_bounds.size + Vector3.ONE * (2.0 * pad)
        _query.shape = _head
        _query.transform = pose * Transform3D(Basis.IDENTITY, _head_bounds.get_center())
        if has_static_obstacle():
            return true

    return false


func shaft_envelope(radians: float) -> ConvexPolygonShape3D:
    var key := ceili(rad_to_deg(radians) * 1000.0)
    if _shaft_envelopes.has(key):
        return _shaft_envelopes[key] as ConvexPolygonShape3D
    var half := deg_to_rad(float(key) / 1000.0) * 0.5
    var radius := _shaft_radius + CLEARANCE + 0.001
    var bottom := (_shaft_center.y - _shaft_height * 0.5) * cos(half) - radius * sin(half) - CLEARANCE
    var top := _shaft_center.y + _shaft_height * 0.5 + radius * sin(half) + CLEARANCE
    var slope := tan(half)
    var base_width := radius / cos(half)
    var offset := 2.0 * maxf(0.0, -bottom)
    var points := PackedVector3Array()
    for y in [bottom, top]:
        var extent: float = base_width + (y + offset) * slope
        for x in [-extent, extent]:
            for z in [-radius, radius]:
                points.append(Vector3(x, y, z))
    var shape := ConvexPolygonShape3D.new()
    shape.points = points
    _shaft_envelopes[key] = shape
    return shape


func has_static_obstacle() -> bool:
    query_count += 1
    var hits := _space.intersect_shape(_query, MAX_RESULTS)
    for hit in hits:
        # Ignore the drone, player, NPCs and other moving physics bodies.
        # The environment is built from StaticBody3D colliders.
        if hit.get("collider") is StaticBody3D:
            return true
    # Conservatively stop if saturated rather than overlooking an obstacle.
    return hits.size() >= MAX_RESULTS
