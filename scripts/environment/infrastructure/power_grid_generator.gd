extends RefCounted

const POLE_HEIGHT := 8.5
const POLE_RADIUS := 0.16
const CABLE_RADIUS := 0.018
const SERVICE_RADIUS := 0.014
const CABLE_SEGMENTS := 8
const GridDamage = preload("res://scripts/environment/infrastructure/power_grid_damage.gd")

var cable_links: Dictionary = {}
var static_cable_count: int = 0
var pilot_poles: Dictionary = {} # full_power_grid_v1
# Legacy selector name; generate() now selects all connected poles.
var grid_damage: Node3D
var current_pole_root: Node3D

var city: Node3D
var poles: Array[Vector3] = []
var connected_poles: Dictionary = {}
var residential_feeders: Dictionary = {} # residential_outage_v1

var concrete: StandardMaterial3D
var metal: StandardMaterial3D
var cable_material: StandardMaterial3D

var cable_surface := SurfaceTool.new()
var map_connections: Array[Dictionary] = []
var main_cable_count := 0
var service_cable_count := 0


func generate(
    city_node: Node3D,
    connections: Dictionary
) -> void:
    city = city_node

    concrete = preload(
        "res://assets/materials/environment/building_concrete.tres"
    ).duplicate()

    concrete.uv1_triplanar = true
    concrete.uv1_world_triplanar = true
    concrete.uv1_scale = Vector3.ONE
    concrete.vertex_color_use_as_albedo = false
    concrete.albedo_color = Color("#b4b2a8")

    metal = StandardMaterial3D.new()
    metal.albedo_color = Color("#777b7d")
    metal.roughness = 0.85

    cable_material = StandardMaterial3D.new()
    cable_material.albedo_color = Color("#252525")
    cable_material.roughness = 1.0

    cable_surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    var spacing: float = city.block_size + city.road_width
    var center := float(city.blocks - 1) * 0.5
    var middle := floori(float(city.blocks) * 0.5)

    for x in range(middle + 1, city.blocks):
        for z in range(1, city.blocks - 1):
            var block_origin := Vector3(
                (float(x) - center) * spacing,
                0.0,
                (float(z) - center) * spacing
            )

            create_pole(
                block_origin + Vector3(0, 0.2, 0)
            )

            create_pole(
                block_origin + Vector3(0, 0.2, 12.0)
            )

    connect_main_network()
    connect_residences(connections)

    select_all_connected_poles()
    if not pilot_poles.is_empty():
        grid_damage = GridDamage.new()
        grid_damage.name = "InteractivePowerGrid"
        grid_damage.set_meta("residential_feeders", residential_feeders.duplicate())
        grid_damage.cable_material = cable_material
        city.add_child(grid_damage)

    var candidates := poles.duplicate()
    poles.clear()

    for base in candidates:
        if connected_poles.has(base):
            build_pole(base)

    print("[PowerGrid] Isolated poles removed: ",
        candidates.size() - poles.size())

    if not poles.is_empty():
        if is_instance_valid(grid_damage):
            current_pole_root = grid_damage.get_pole_root(poles[0])
        create_transformer(poles[0])
        current_pole_root = null

    build_cable_batches()

    var mesh: Mesh = cable_surface.commit() if static_cable_count > 0 else null

    if mesh != null or not map_connections.is_empty():
        var visual := MeshInstance3D.new()
        visual.name = "PowerGridCables"
        visual.set_meta("map_connections", map_connections.duplicate(true))
        visual.mesh = mesh
        visual.material_override = cable_material
        visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        city.add_child(visual)

    print(
        "[PowerGrid] Poles: ", poles.size(),
        " | Main cables: ", main_cable_count,
        " | Residential connections: ", service_cable_count
    )


func create_pole(base: Vector3) -> void:
    var layout = preload(
        "res://scripts/environment/layout/organic_residential_layout.gd"
    )

    if layout.distance_to_road(base) < layout.ROAD_WIDTH * 0.5 + 1.5:
        return

    poles.append(base)


func build_pole(base: Vector3) -> void:
    poles.append(base)
    if is_instance_valid(grid_damage) and pilot_poles.has(base):
        current_pole_root = grid_damage.create_pole_root(base)

    var shaft := CylinderMesh.new()
    shaft.bottom_radius = POLE_RADIUS
    shaft.top_radius = 0.095
    shaft.height = POLE_HEIGHT
    shaft.radial_segments = 8
    shaft.rings = 0

    var visual := add_mesh(
        shaft,
        base + Vector3.UP * POLE_HEIGHT * 0.5,
        concrete,
        "PowerPole"
    )

    var body := StaticBody3D.new()
    visual.add_child(body)

    var collision := CollisionShape3D.new()
    var shape := CylinderShape3D.new()
    shape.radius = POLE_RADIUS
    shape.height = POLE_HEIGHT
    collision.shape = shape
    body.add_child(collision)
    if is_instance_valid(current_pole_root):
        grid_damage.register_pole_body(base, body)

    add_box(
        base + Vector3(0, POLE_HEIGHT - 0.35, 0),
        Vector3(1.15, 0.10, 0.12),
        metal
    )

    for offset in [-0.42, 0.0, 0.42]:
        var insulator := CylinderMesh.new()
        insulator.top_radius = 0.085
        insulator.bottom_radius = 0.085
        insulator.height = 0.20
        insulator.radial_segments = 6
        insulator.rings = 0

        add_mesh(
            insulator,
            base + Vector3(offset, POLE_HEIGHT - 0.20, 0),
            metal,
            "PowerInsulator"
        )

    current_pole_root = null


func connect_main_network() -> void:
    for i in range(poles.size()):
        for j in range(i + 1, poles.size()):
            var a := poles[i]
            var b := poles[j]

            var distance := a.distance_to(b)

            if absf(a.x - b.x) > 0.1:
                continue

            if distance > 25.0:
                continue

            connected_poles[a] = true
            connected_poles[b] = true

            for offset in [-0.42, 0.0, 0.42]:
                var attachment := Vector3(
                    offset,
                    POLE_HEIGHT - 0.10,
                    0
                )

                add_cable(
                    a + attachment,
                    b + attachment,
                    distance * 0.025,
                    CABLE_RADIUS,
                    a, b
                )

                main_cable_count += 1


func connect_residences(connections: Dictionary) -> void:
    for house_origin in connections:
        var endpoint: Vector3 = connections[house_origin]

        var nearest := Vector3.ZERO
        var nearest_distance := INF

        for pole in poles:
            # Prefer poles behind the residential facade.
            if pole.z < endpoint.z:
                continue

            var distance := Vector2(
                pole.x - endpoint.x,
                pole.z - endpoint.z
            ).length()

            if distance < nearest_distance:
                nearest_distance = distance
                nearest = pole

        if nearest_distance == INF:
            continue

        connected_poles[nearest] = true
        residential_feeders[house_origin] = nearest

        var attachment := nearest + Vector3(
            0, POLE_HEIGHT - 0.85, 0
        )

        add_cable(
            attachment,
            endpoint,
            0.25,
            SERVICE_RADIUS,
            nearest, null, house_origin
        )

        service_cable_count += 1


func add_cable(
    start: Vector3,
    end: Vector3,
    sag: float,
    radius: float,
    pole_a: Vector3,
    pole_b: Variant,
    house_origin: Variant = null
) -> void:
    map_connections.append({
        "start": Vector2(start.x, start.z),
        "end": Vector2(end.x, end.z),
        "main": is_equal_approx(radius, CABLE_RADIUS)
    })

    var key := str(pole_a) + ":" + (str(pole_b) if pole_b != null else str(end))
    if house_origin != null:
        key += ":house:" + str(house_origin)
    if not cable_links.has(key):
        cable_links[key] = {"a":pole_a,"b":pole_b,"cables":[],"house":house_origin}
    cable_links[key]["cables"].append({"start":start,"end":end,"sag":sag,"radius":radius})


func emit_cable(start: Vector3, end: Vector3, sag: float, radius: float) -> void:
    for i in range(CABLE_SEGMENTS):
        var t0 := float(i) / CABLE_SEGMENTS
        var t1 := float(i + 1) / CABLE_SEGMENTS

        var a := cable_point(start, end, sag, t0)
        var b := cable_point(start, end, sag, t1)

        add_cable_segment(a, b, radius)


# All existing connected poles and spans are interactive; no extra poles.
func select_all_connected_poles() -> void:
    pilot_poles.clear()
    for base in poles:
        if connected_poles.has(base):
            pilot_poles[base] = true


func build_cable_batches() -> void:
    var static_surface := cable_surface
    for link in cable_links.values():
        var interactive: bool = is_instance_valid(grid_damage) and (pilot_poles.has(link["a"]) or (link["b"] != null and pilot_poles.has(link["b"])))
        if interactive:
            cable_surface = SurfaceTool.new()
            cable_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
        else:
            cable_surface = static_surface
        if not interactive:
            static_cable_count += link["cables"].size()
        for cable in link["cables"]:
            emit_cable(cable["start"],cable["end"],cable["sag"],cable["radius"])
        if interactive:
            grid_damage.add_link(link["cables"],cable_surface.commit(),link["a"],link["b"],link.get("house"))
    cable_surface = static_surface
    if is_instance_valid(grid_damage):
        print("[PowerGrid] Interactive network: ",pilot_poles.size()," poles | ",grid_damage.link_records.size()," links")
        print("[PowerGrid] Interactive bases: ",pilot_poles.keys())
    cable_links.clear()


func cable_point(
    start: Vector3,
    end: Vector3,
    sag: float,
    t: float
) -> Vector3:
    var point := start.lerp(end, t)
    point.y -= 4.0 * sag * t * (1.0 - t)
    return point


func add_cable_segment(
    a: Vector3,
    b: Vector3,
    radius: float
) -> void:
    var direction := (b - a).normalized()

    var reference := Vector3.UP

    if absf(direction.dot(reference)) > 0.95:
        reference = Vector3.RIGHT

    var u := direction.cross(reference).normalized()
    var v := direction.cross(u).normalized()

    for side in range(4):
        var angle0 := TAU * float(side) / 4.0
        var angle1 := TAU * float(side + 1) / 4.0

        var n0 := u * cos(angle0) + v * sin(angle0)
        var n1 := u * cos(angle1) + v * sin(angle1)

        var a0 := a + n0 * radius
        var a1 := a + n1 * radius
        var b0 := b + n0 * radius
        var b1 := b + n1 * radius

        add_vertex(a0, n0)
        add_vertex(b0, n0)
        add_vertex(a1, n1)

        add_vertex(a1, n1)
        add_vertex(b0, n0)
        add_vertex(b1, n1)


func add_vertex(point: Vector3, normal: Vector3) -> void:
    cable_surface.set_normal(normal)
    cable_surface.add_vertex(point)


func create_transformer(base: Vector3) -> void:
    var tank := CylinderMesh.new()
    tank.top_radius = 0.42
    tank.bottom_radius = 0.42
    tank.height = 0.95
    tank.radial_segments = 12
    tank.rings = 0

    add_mesh(
        tank,
        base + Vector3(0.48, 6.3, 0),
        metal,
        "PowerTransformer"
    )

    for y in [5.95, 6.65]:
        add_box(
            base + Vector3(0.38, y, 0),
            Vector3(0.85, 0.08, 0.18),
            metal
        )


func add_box(
    position_value: Vector3,
    size_value: Vector3,
    material: Material
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = size_value

    add_mesh(mesh, position_value, material, "PowerGridDetail")


func add_mesh(
    mesh: Mesh,
    position_value: Vector3,
    material: Material,
    node_name: String
) -> MeshInstance3D:
    var visual := MeshInstance3D.new()
    visual.name = node_name
    visual.mesh = mesh
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    if is_instance_valid(current_pole_root):
        current_pole_root.add_child(visual)
        visual.position = position_value - current_pole_root.position
    else:
        city.add_child(visual)
        visual.position = position_value

    return visual
