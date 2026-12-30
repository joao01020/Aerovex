extends Node3D
## Standing poles; event-driven flexible cables. # full_power_grid_v1 # cable_pull_only_v1
signal link_broken(link_id: int)
signal link_repaired(link_id: int) # cable_repair_v1

const Contact = preload("res://scripts/environment/infrastructure/power_grid_contact.gd")
const Sparks = preload("res://scripts/effects/impact_sparks.gd")
const CableEffects = preload("res://scripts/environment/infrastructure/power_grid_cable_effects.gd") # power_grid_cable_effects_v1
const BREAK_SPEED := 10.0
const COLLISION_SEGMENTS := 4

var pole_records: Array[Dictionary] = []
var link_records: Array[Dictionary] = []
var pole_indices: Dictionary = {}
var cable_material: Material
var spark_limit: int = 0
var cable_effects := CableEffects.new()
var _pole_outage_counts: Dictionary = {}


func create_pole_root(base: Vector3) -> Node3D:
    var root := Node3D.new()
    root.name = "InteractivePowerPole"
    add_child(root, true)
    root.position = base
    pole_indices[base] = pole_records.size()
    pole_records.append({"root": root, "body": null, "fallen": false, "links": [], "tween": null})
    return root


func get_pole_root(base: Vector3) -> Node3D:
    if not pole_indices.has(base):
        return null
    return pole_records[int(pole_indices[base])]["root"] as Node3D


func register_pole_body(base: Vector3, body: StaticBody3D) -> void:
    var pole_id: int = pole_indices[base]
    body.set_script(Contact)
    body.grid = self
    body.element_id = pole_id
    body.pole = true
    body.add_to_group("interactive_power_grid")
    pole_records[pole_id]["body"] = body


func add_link(cables: Array, mesh: Mesh, pole_a: Vector3, pole_b: Variant, house_origin: Variant = null) -> void:
    var link_id := link_records.size()
    var a_id := int(pole_indices.get(pole_a, -1))
    var b_id := int(pole_indices.get(pole_b, -1)) if pole_b != null else -1
    var root := Node3D.new()
    root.name = "InteractivePowerLink"
    add_child(root, true)
    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.material_override = cable_material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(visual)
    var body := Contact.new()
    body.name = "CableContact"
    body.grid = self
    body.element_id = link_id
    root.add_child(body)
    body.add_to_group("interactive_power_grid")
    for cable in cables:
        for i in range(COLLISION_SEGMENTS):
            var a := cable_point(cable, float(i) / COLLISION_SEGMENTS)
            var b := cable_point(cable, float(i + 1) / COLLISION_SEGMENTS)
            var direction := b - a
            if direction.length_squared() <= 0.0001:
                continue
            var capsule := CapsuleShape3D.new()
            capsule.radius = 0.045
            capsule.height = direction.length() + capsule.radius * 2.0
            var shape := CollisionShape3D.new()
            shape.shape = capsule
            body.add_child(shape)
            shape.transform = Transform3D(Basis(Quaternion(Vector3.UP, direction.normalized())), (a + b) * 0.5)
    link_records.append({"id":link_id,"root":root,"visual":visual,"rest_mesh":mesh,"body":body,"rest_layer":body.collision_layer,"rest_mask":body.collision_mask,"cables":cables,"a":a_id,"b":b_id,"broken":false,"tween":null,"pole_a":pole_a,"pole_b":pole_b,"house":house_origin})
    for pole_id in [a_id,b_id]:
        if pole_id >= 0:
            pole_records[pole_id]["links"].append(link_id)


func cable_point(cable: Dictionary, t: float) -> Vector3:
    var a: Vector3 = cable["start"]
    var b: Vector3 = cable["end"]
    var point := a.lerp(b, t)
    point.y -= 4.0 * float(cable["sag"]) * t * (1.0 - t)
    return point


func receive_contact(is_pole: bool, id: int, speed: float, impact_position: Vector3, _motion: Vector3) -> void:
    # Poles are scenery with permanent colliders; only the drone receives damage.
    if is_pole or not is_finite(speed) or speed < 2.0:
        return
    if id < 0 or id >= link_records.size() or link_records[id]["broken"]:
        return
    if speed < BREAK_SPEED:
        if not link_records[id].get("pull_active", false):
            sway_link(id, speed)
        return
    break_link(id)
    emit_sparks(impact_position)


func receive_cable_pull(id: int, speed: float, impact_position: Vector3, motion: Vector3,
        effort: float, duration: float, started: bool) -> void:
    if id < 0 or id >= link_records.size():
        return
    var record: Dictionary = link_records[id]
    if record["broken"] or not is_finite(speed) or not is_finite(effort) or not is_finite(duration):
        return
    # Strong impacts still break a cable immediately, without moving the poles.
    if speed >= BREAK_SPEED:
        break_link(id)
        emit_sparks(impact_position)
        return
    if started or not record.get("pull_active", false):
        var old_tween: Tween = record["tween"]
        if old_tween != null and old_tween.is_running():
            old_tween.kill()
        record["tween"] = null
        cable_effects.begin_pull(self, record, impact_position, motion)
    var tension: float = record.get("pull_tension", 0.0)
    tension = maxf(tension, clampf(0.04 + speed / BREAK_SPEED * 0.55, 0.04, 0.9))
    # Dimensionless gameplay tuning: command strength and continued contact
    # increase tension; speed is an additional contribution, not the only cause.
    var held := clampf(effort, 0.0, 1.0)
    tension += clampf(duration, 0.0, 0.12) * held * (0.60 + 0.32 * clampf(speed / BREAK_SPEED, 0.0, 1.0))
    if tension >= 1.0:
        break_link(id)
        emit_sparks(impact_position)
        return
    record["pull_tension"] = tension
    cable_effects.apply_pull(record, tension, COLLISION_SEGMENTS)


func end_cable_pull(id: int) -> void:
    if id < 0 or id >= link_records.size():
        return
    var record: Dictionary = link_records[id]
    if not record["broken"] and record.get("pull_active", false):
        cable_effects.release_pull(self, record, COLLISION_SEGMENTS)


func sway_link(id: int, speed: float = 4.0) -> void:
    cable_effects.sway(self, link_records[id], speed, COLLISION_SEGMENTS, BREAK_SPEED)

func break_link(id: int) -> void:
    if id < 0 or id >= link_records.size():
        return
    var record: Dictionary = link_records[id]
    if record["broken"]:
        return
    record["broken"] = true
    record["pull_active"] = false
    record["pull_tension"] = 0.0
    var tween: Tween = record["tween"]
    if tween != null and tween.is_running():
        tween.kill()
    var visual: MeshInstance3D = record["visual"]
    visual.hide()
    var body = record["body"]
    body.disabled = true
    body.collision_layer = 0
    body.collision_mask = 0
    create_loose_ends(record)
    record.erase("sag_meshes")
    record.erase("repair_bounds")
    call_deferred("finish_cable_break", id)
    link_broken.emit(id)


func finish_cable_break(id: int) -> void:
    var record: Dictionary = link_records[id]
    if not record["broken"]:
        return
    cable_effects.register_sparks(self, record)
    cable_effects.refresh_settled(self, record)


func is_pole_energized(pole_id: int) -> bool:
    return pole_id >= 0 and int(_pole_outage_counts.get(pole_id, 0)) == 0


func set_pole_outage_count(pole_id: int, change: int) -> void:
    if pole_id < 0 or pole_id >= pole_records.size():
        return
    var count := maxi(0, int(_pole_outage_counts.get(pole_id, 0)) + change)
    if count == 0:
        _pole_outage_counts.erase(pole_id)
    else:
        _pole_outage_counts[pole_id] = count
        var base: Vector3 = pole_records[pole_id]["root"].position
        if cable_effects._spark_entries.has(base):
            cable_effects.remove_spark(base)


func get_repair_bounds(id: int) -> AABB:
    var record: Dictionary = link_records[id]
    # Bounds include original cable, loose wires and pole bases. No scene query.
    if record.has("repair_bounds"):
        return record["repair_bounds"]
    var first: Vector3 = record["cables"][0]["start"]
    var bounds := AABB(to_global(first), Vector3.ZERO)
    for cable in record["cables"]:
        for p in [cable["start"], cable["end"], cable_point(cable, 0.5)]:
            bounds = bounds.expand(to_global(p))
    for base in [record["pole_a"], record["pole_b"]]:
        if base != null:
            bounds = bounds.expand(to_global(base))
    var loose = record.get("settled_wire")
    if is_instance_valid(loose):
        for path in loose.get_meta("wire_paths", []):
            for point in path:
                bounds = bounds.expand(to_global(point))
    bounds = bounds.grow(0.65)
    record["repair_bounds"] = bounds
    return bounds


func repair_link(id: int) -> bool:
    if id < 0 or id >= link_records.size():
        return false
    var record: Dictionary = link_records[id]
    if not record["broken"]:
        return false
    var visual: MeshInstance3D = record["visual"]
    var body = record["body"]
    if not is_instance_valid(visual) or not is_instance_valid(body):
        return false
    var tween: Tween = record["tween"]
    if tween != null and tween.is_running():
        tween.kill()
    record["tween"] = null
    record["broken"] = false
    record["pull_active"] = false
    record["pull_tension"] = 0.0
    record["pull_level"] = -1
    record["sag_level"] = 0
    record.erase("sag_meshes")
    # Reuse exactly the original suspended mesh and existing collider shapes.
    cable_effects.apply_pull(record, 0.0, COLLISION_SEGMENTS)
    visual.show()
    body.disabled = false
    body.collision_layer = int(record["rest_layer"])
    body.collision_mask = int(record["rest_mask"])
    body.last_contact_ms = -10000
    body.last_tier = -1
    var loose = record.get("settled_wire")
    if is_instance_valid(loose):
        loose.hide()
        loose.queue_free()
    record.erase("settled_wire")
    for stub in record.get("loose_stubs", []):
        if is_instance_valid(stub):
            stub.hide()
            stub.queue_free()
    record.erase("loose_stubs")
    record.erase("repair_bounds")
    cable_effects.remove_link_sparks(id)
    # Listeners restore lighting only after the cable and colliders are back.
    link_repaired.emit(id)
    return true


func create_loose_ends(record: Dictionary) -> void:
    # Temporary stubs move with the poles; long wire meshes settle afterward.
    record["loose_stubs"] = []
    for side in range(2):
        var pole_id: int = record["a"] if side == 0 else record["b"]
        var parent: Node3D = self
        if pole_id >= 0:
            parent = pole_records[pole_id]["root"]
        var parent_inverse := parent.global_transform.affine_inverse()
        var tool := SurfaceTool.new()
        tool.begin(Mesh.PRIMITIVE_TRIANGLES)
        for cable in record["cables"]:
            var endpoint: Vector3 = cable["start"] if side == 0 else cable["end"]
            var other: Vector3 = cable["end"] if side == 0 else cable["start"]
            var horizontal := (other - endpoint).normalized()
            var tip := endpoint + horizontal * 0.38 + Vector3.DOWN * 0.85
            var a := parent_inverse * (global_transform * endpoint)
            var b := parent_inverse * (global_transform * tip)
            var direction := b - a
            var cylinder := CylinderMesh.new()
            cylinder.top_radius = float(cable["radius"])
            cylinder.bottom_radius = float(cable["radius"])
            cylinder.height = direction.length()
            cylinder.radial_segments = 4
            cylinder.rings = 0
            tool.append_from(cylinder,0,Transform3D(Basis(Quaternion(Vector3.UP,direction.normalized())),(a+b)*0.5))
        var mesh := tool.commit()
        if mesh != null:
            var loose := MeshInstance3D.new()
            loose.name = "BrokenCableEnd"
            loose.mesh = mesh
            loose.material_override = cable_material
            loose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            parent.add_child(loose)
            record["loose_stubs"].append(loose)


func emit_sparks(world_position: Vector3) -> void:
    if spark_limit >= 3:
        return
    spark_limit += 1
    var sparks := Sparks.new()
    add_child(sparks)
    sparks.global_position = world_position
    sparks.tree_exited.connect(func(): spark_limit = maxi(0,spark_limit - 1))
    sparks.burst(2.0) # 24 short-lived particles, no light node.
