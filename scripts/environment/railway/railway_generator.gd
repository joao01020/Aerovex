extends Node3D

const Layout = preload(
    "res://scripts/environment/railway/railway_layout.gd"
)

const STEEL = preload(
    "res://assets/materials/environment/subway_metal.tres"
)

const CONCRETE = preload(
    "res://assets/materials/environment/concrete_worn.tres"
)

const BALLAST = preload(
    "res://assets/materials/environment/park_path.tres"
)

const SLEEPER_SPACING := 0.625

var cable_material := StandardMaterial3D.new()
signal startup_railway_finished
var startup_railway_complete := false


func _ready() -> void:
    cable_material.albedo_color = Color("#34383b")
    cable_material.roughness = 0.85

    var terrain := get_node("../Terrain")
    var terrain_size: float = terrain.get("terrain_size")
    var half := terrain_size * 0.5
    var start := -half

    var startup := get_node_or_null("/root/StartupController")
    var incremental := startup != null and bool(startup.call("use_incremental_startup"))
    var slice_started := Time.get_ticks_usec()

    while start < half:
        if incremental and Time.get_ticks_usec() - slice_started >= 6000:
            await get_tree().process_frame
            slice_started = Time.get_ticks_usec()
        var length := minf(
            Layout.SEGMENT_LENGTH,
            half - start
        )

        create_segment(start, length)
        start += length

    print("[Railway] Length: ", terrain_size, " meters")
    startup_railway_complete = true
    startup_railway_finished.emit()


func create_segment(start: float, length: float) -> void:
    var segment := Node3D.new()
    segment.name = "RailwaySegment"
    add_child(segment)

    segment.position = Vector3(
        Layout.CENTER_X,
        Layout.GROUND_HEIGHT,
        start + length * 0.5
    )

    for side in [-1.0, 1.0]:
        var x: float = float(side) * Layout.TRACK_SPACING * 0.5

        # Ballast foundation.
        box(
            segment,
            Vector3(x, 0.12, 0),
            Vector3(3.4, 0.24, length),
            BALLAST,
            true
        )

        create_sleepers(segment, x, length)

        # Continuous steel rails.
        for rail_side in [-1.0, 1.0]:
            var rail_x: float = x + float(rail_side) * Layout.TRACK_GAUGE * 0.5

            box(
                segment,
                Vector3(rail_x, 0.37, 0),
                Vector3(0.14, 0.16, length),
                STEEL
            )

        # Overhead contact wire.
        box(
            segment,
            Vector3(x, 5.5, 0),
            Vector3(0.025, 0.025, length),
            cable_material
        )

    create_electrification(segment, -length * 0.5 + 0.5)

    if "--disable-railway-batching" not in OS.get_cmdline_user_args():
        optimize_segment(segment)


func create_sleepers(
    parent: Node3D,
    x: float,
    length: float
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = Vector3(2.6, 0.12, 0.24)
    mesh.material = CONCRETE

    var count := int(floor(length / SLEEPER_SPACING))

    var multimesh := MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = mesh
    multimesh.instance_count = count

    for i in range(count):
        var z := -length * 0.5 + (
            float(i) + 0.5
        ) * SLEEPER_SPACING

        multimesh.set_instance_transform(
            i,
            Transform3D(
                Basis.IDENTITY,
                Vector3(x, 0.28, z)
            )
        )

    var visual := MultiMeshInstance3D.new()
    visual.multimesh = multimesh
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    parent.add_child(visual)


func create_electrification(
    parent: Node3D,
    z: float
) -> void:
    for side in [-1.0, 1.0]:
        var x: float = float(side) * 5.2

        box(
            parent,
            Vector3(x, 0.2, z),
            Vector3(0.65, 0.4, 0.65),
            CONCRETE,
            true
        )

        box(
            parent,
            Vector3(x, 3.2, z),
            Vector3(0.18, 6.4, 0.18),
            STEEL,
            true
        )

        box(
            parent,
            Vector3(float(side) * 2.25, 5.95, z),
            Vector3(0.06, 0.9, 0.06),
            STEEL
        )

    box(
        parent,
        Vector3(0, 6.4, z),
        Vector3(10.6, 0.16, 0.16),
        STEEL
    )


func box(
    parent: Node3D,
    center: Vector3,
    size: Vector3,
    material: Material,
    solid: bool = false
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh.material = material

    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    parent.add_child(visual)
    visual.position = center

    if solid:
        var body := StaticBody3D.new()
        visual.add_child(body)

        var shape := BoxShape3D.new()
        shape.size = size

        var collision := CollisionShape3D.new()
        collision.shape = shape
        body.add_child(collision)


func optimize_segment(segment: Node3D) -> void:
    var groups: Dictionary = {}

    for child in segment.get_children():
        if not child is MeshInstance3D:
            continue

        var visual := child as MeshInstance3D

        if visual.mesh == null:
            continue

        var material := visual.mesh.surface_get_material(0)

        if not groups.has(material):
            groups[material] = []

        groups[material].append(visual)

    for material in groups:
        var parts: Array = groups[material]

        if parts.size() <= 1:
            continue

        var tool := SurfaceTool.new()
        tool.begin(Mesh.PRIMITIVE_TRIANGLES)

        for visual in parts:
            tool.append_from(
                visual.mesh,
                0,
                visual.transform
            )

        var merged_mesh := tool.commit()

        if merged_mesh == null:
            continue

        var merged := MeshInstance3D.new()
        merged.name = "RailwayMaterialBatch"
        merged.mesh = merged_mesh
        merged.material_override = material
        merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

        segment.add_child(merged)

        for visual in parts:
            for child in visual.get_children():
                child.reparent(segment, true)

            segment.remove_child(visual)
            visual.queue_free()
