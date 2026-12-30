extends Node3D

var world: Node
var atmosphere: Node
var streetlights: Node3D

var mesh: PlaneMesh



var contacts: MultiMesh
var cast_batch: MultiMesh
var dynamic_batch: MultiMesh

var entries: Array[Dictionary] = []

var clock := 0.0
var static_clock := 0.0

var initialized := false


func _ready() -> void:

    world = get_parent().get_parent()
    atmosphere = get_parent()

    streetlights = world.get_node_or_null(
        "Streetlights"
    ) as Node3D

    var material := ShaderMaterial.new()

    material.shader = preload(
        "res://shaders/environment/contact_shadow.gdshader"
    )

    mesh = PlaneMesh.new()
    mesh.size = Vector2.ONE
    mesh.material = material

    dynamic_batch = batch(
        "DynamicContactShadows", 32
    )



func batch(
    batch_name: String,
    count: int
) -> MultiMesh:

    var mm := MultiMesh.new()

    mm.transform_format = MultiMesh.TRANSFORM_3D

    mm.use_colors = true
    mm.mesh = mesh

    mm.instance_count = count
    mm.visible_instance_count = 0

    var visual := MultiMeshInstance3D.new()

    visual.name = batch_name
    visual.multimesh = mm

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)

    return mm


func put(
    mm: MultiMesh,
    i: int,
    point: Vector3,
    normal: Vector3,
    direction: Vector3,
    width: float,
    length: float,
    opacity: float
) -> void:

    var up := normal.normalized()

    var forward := (
        direction - up * direction.dot(up)
    )

    if forward.length_squared() < 0.001:

        forward = (
            Vector3.FORWARD
            - up * Vector3.FORWARD.dot(up)
        )

    forward = forward.normalized()

    var right := up.cross(forward).normalized()

    mm.set_instance_transform(
        i,
        Transform3D(
            Basis(
                right * width,
                up,
                forward * length
            ),
            point + up * 0.014
        )
    )

    mm.set_instance_color(
        i,
        Color(
            1.0, 1.0, 1.0,
            clampf(opacity, 0.0, 1.0)
        )
    )


func ground(
    from: Vector3,
    down: float,
    actor: Node3D = null
) -> Dictionary:

    var query := PhysicsRayQueryParameters3D.create(
        from,
        from - Vector3.UP * down
    )

    if actor is CollisionObject3D:

        var excluded: Array[RID] = [
            actor.get_rid()
        ]

        query.exclude = excluded

    return (
        get_world_3d()
        .direct_space_state
        .intersect_ray(query)
    )


# ==============================================
# REAL WORLD LIGHT DIRECTION
# ==============================================

func source(point: Vector3) -> Vector3:

    var daylight := float(
        atmosphere.call("get_daylight")
    )

    var sun_or_moon := atmosphere.get(
        "sun" if daylight > 0.5 else "moon"
    ) as DirectionalLight3D

    var direction := Vector3.FORWARD

    if is_instance_valid(sun_or_moon):

        direction = (
            -sun_or_moon.global_transform.basis.z
        )

        direction.y = 0.0

        if direction.length_squared() > 0.001:

            direction = direction.normalized()

        else:
            direction = Vector3.FORWARD

    # Weak natural moon shadows during the night.

    var strength := lerpf(
        0.055, 0.15, daylight
    )

    var best := 0.0

    if is_instance_valid(streetlights):

        var lights: Array = streetlights.get(
            "lights"
        )

        for node in lights:

            var light := node as OmniLight3D

            if not is_instance_valid(light):
                continue

            if not light.visible:
                continue

            if light.light_energy < 0.02:
                continue

            if light.global_position.y <= point.y + 0.2:
                continue

            var delta := (
                point - light.global_position
            )

            var influence := (
                1.0 - smoothstep(
                    2.0,
                    light.omni_range,
                    delta.length()
                )
            ) * clampf(
                light.light_energy / 1.8,
                0.0, 1.0
            )

            if influence > best:

                delta.y = 0.0

                if delta.length_squared() > 0.001:

                    direction = delta.normalized()
                    best = influence

    strength = lerpf(
        strength, 0.30, best
    )

    return Vector3(
        direction.x,
        strength,
        direction.z
    )


# ==============================================
# STATIC CONTACT OCCLUSION
# ==============================================

func init_static() -> void:

    var city := world.get_node_or_null(
        "City"
    ) as Node3D

    if not is_instance_valid(city):
        return

    if is_instance_valid(streetlights):

        var bases: Array = streetlights.get(
            "pole_bases"
        )

        for base in bases:

            var point := streetlights.to_global(
                base
            )

            if bool(
                streetlights.call(
                    "is_residential_area", base
                )
            ):

                var hit := ground(
                    point + Vector3(0.27, 0.6, 0.0),
                    2.0
                )

                if not hit.is_empty():

                    point.y = hit["position"].y

            entries.append({
                "point": point,
                "direction": Vector3.FORWARD,
                "pole": true
            })

    var bench_count := 0

    for item in city.get_meta(
        "street_bench_placements", []
    ):

        var p: Vector4 = item

        entries.append({
            "point": city.to_global(
                Vector3(p.x, p.y, p.z)
            ),
            "direction": Basis(
                Vector3.UP, p.w
            ).z,
            "pole": false
        })

        bench_count += 1

    contacts = batch(
        "StaticContactAO",
        entries.size() + bench_count * 4
    )

    cast_batch = batch(
        "StaticCastShadows",
        entries.size()
    )

    var slot := 0

    for e in entries:

        put(
            contacts,
            slot,
            e["point"],
            Vector3.UP,
            e["direction"],
            0.85 if e["pole"] else 2.12,
            0.85 if e["pole"] else 0.9,
            0.22
        )

        slot += 1

        if not e["pole"]:

            var forward: Vector3 = e["direction"]

            var right := Vector3.UP.cross(
                forward
            ).normalized()

            for x in [-0.65, 0.65]:

                for z in [-0.18, 0.18]:

                    var point: Vector3 = (
                        e["point"]
                        + right * x
                        + forward * z
                    )

                    put(
                        contacts,
                        slot,
                        point,
                        Vector3.UP,
                        forward,
                        0.26, 0.24, 0.18
                    )

                    slot += 1

    contacts.visible_instance_count = slot

    initialized = true

    print(
        "[ContactShadows] Static objects: ",
        entries.size()
    )

    print(
        "[ContactShadows] AO instances: ",
        slot
    )


# ==============================================
# DIRECTIONAL STATIC SHADOWS
# ==============================================

func update_static(camera: Camera3D) -> void:

    for i in range(entries.size()):

        var e := entries[i]

        var p: Vector3 = e["point"]

        if p.distance_to(
            camera.global_position
        ) > 75.0:

            cast_batch.set_instance_color(
                i,
                Color(1, 1, 1, 0)
            )

            continue

        var s := source(p)

        var direction := Vector3(
            s.x, 0, s.z
        )

        var length := (
            2.2 if e["pole"] else 1.5
        )

        # Shorten shadows near changes in ground height.

        var endpoint := (
            p + direction * length * 0.70
        )

        var hit := ground(
            endpoint + Vector3.UP * 0.45,
            1.0
        )

        if not hit.is_empty():

            var endpoint_y: float = hit["position"].y

            if absf(endpoint_y - p.y) > 0.12:

                length = 0.55

        put(
            cast_batch,
            i,
            p + direction * length * 0.37,
            Vector3.UP,
            direction,
            0.30 if e["pole"] else 1.45,
            length,
            s.y * 0.75
        )

    cast_batch.visible_instance_count = (
        entries.size()
    )


# ==============================================
# DRONE AND NPC SHADOWS
# ==============================================

func actor_shadow(
    actor: Node3D,
    camera: Camera3D,
    slot: int,
    drone: bool
) -> int:

    if slot + 2 > dynamic_batch.instance_count:
        return slot

    if not actor.is_visible_in_tree():
        return slot

    if actor.global_position.distance_to(
        camera.global_position
    ) > 65.0:
        return slot

    var origin := actor.global_position

    var hit := ground(
        origin + Vector3.UP * (
            0.15 if drone else 0.06
        ),
        35.0 if drone else 1.2,
        actor
    )

    if hit.is_empty():
        return slot

    var p: Vector3 = hit["position"]

    var normal: Vector3 = hit["normal"]

    if normal.y < 0.65:
        return slot

    var height := maxf(
        origin.y - p.y, 0.0
    )

    var sleeping := str(
        actor.get_meta(
            "contact_shadow_kind", "npc"
        )
    ) == "sleeping"

    var width := 0.72 if sleeping else 0.65

    var length := 2.0 if sleeping else 0.65

    var direction := (
        actor.global_transform.basis.z
    )

    var s := source(origin)

    var light_dir := Vector3(
        s.x, 0, s.z
    )

    var fade := 1.0

    if drone:

        fade = 1.0 - smoothstep(
            8.0, 24.0, height
        )

        width = 0.85 + height * 0.10

        length = width

    if fade < 0.01:
        return slot

    var ao := (
        0.19 if not drone
        else 0.22 * (
            1.0 - smoothstep(
                0.1, 1.0, height
            )
        )
    )

    put(
        dynamic_batch,
        slot,
        p,
        normal,
        direction,
        width,
        length,
        ao
    )

    var offset := (
        minf(height * 0.28, 4.0)
        if drone else 0.37
    )

    put(
        dynamic_batch,
        slot + 1,
        p + light_dir * offset,
        normal,
        light_dir,
        width,
        length + 0.8,
        s.y * fade
    )

    return slot + 2


# ==============================================
# LOW FREQUENCY UPDATES
# ==============================================

func _physics_process(delta: float) -> void:

    clock += delta
    static_clock += delta

    if clock < 0.10:
        return

    clock = 0.0

    if not initialized:

        init_static()

    if not initialized:
        return

    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return

    if static_clock >= 0.5:

        static_clock = 0.0

        update_static(camera)

    var slot := 0

    for node in get_tree().get_nodes_in_group(
        "contact_shadow_actor"
    ):

        var actor := node as Node3D

        if actor != null:

            slot = actor_shadow(
                actor, camera, slot, false
            )

    dynamic_batch.visible_instance_count = slot
