extends RefCounted

const RiverLayout = preload(
    "res://scripts/environment/infrastructure/river_layout.gd"
)

const TrafficSign = preload(
    "res://scripts/environment/infrastructure/traffic_sign.gd"
)


func generate(city: Node3D) -> void:
    var root := Node3D.new()
    root.name = "TrafficSigns"
    city.add_child(root)

    for z in [-54.0, -18.0, 18.0, 54.0]:
        if is_equal_approx(z, 54.0):
            # Move the two existing signs to the sidewalks, before the flare.
            create_sign(
                root, Vector3(-69.0, 0.2, 58.65),
                -90.0, TrafficSign.SignType.STOP, true
            )
            create_sign(
                root, Vector3(-39.0, 0.2, 49.35),
                90.0, TrafficSign.SignType.STOP, true
            )
        else:
            create_sign(
                root,
                Vector3(-62.0, 0.2, z + 4.6),
                -90.0,
                TrafficSign.SignType.STOP
            )

            create_sign(
                root,
                Vector3(-46.0, 0.2, z - 4.6),
                90.0,
                TrafficSign.SignType.STOP
            )

        if z not in [-18.0, 54.0]:
            create_sign(
                root,
                Vector3(-49.5, 0.2, z - 10.0),
                180.0,
                TrafficSign.SignType.PEDESTRIAN_CROSSING
            )

        if z not in [-54.0, 18.0]:
            create_sign(
                root,
                Vector3(-58.5, 0.2, z + 10.0),
                0.0,
                TrafficSign.SignType.PEDESTRIAN_CROSSING
            )

    create_residential_warnings(root)
    create_bridge_warnings(root)

    print("[TrafficSigns] Signs generated: ", root.get_child_count())

    if "--disable-traffic-sign-region-batching" not in OS.get_cmdline_user_args():
        batch_sign_regions(root)



func create_sign(
    root: Node3D,
    location: Vector3,
    heading: float,
    type: int,
    keep_in_cleanup: bool = false
) -> void:
    var city := root.get_parent()

    if not keep_in_cleanup and city != null and city.has_method("is_urban_cleanup_point"):
        if city.call("is_urban_cleanup_point", location):
            print("[UrbanCleanup] Traffic sign removed: ", location)
            return

    var sign_node := TrafficSign.new()

    sign_node.sign_type = type
    sign_node.position = location
    sign_node.rotation_degrees.y = heading

    root.add_child(sign_node)


func create_residential_warnings(root: Node3D) -> void:
    create_sign(
        root,
        Vector3(56.32108, 0.05, 21.30634),
        172.70747,
        TrafficSign.SignType.SHARP_CURVE_LEFT
    )

    create_sign(
        root,
        Vector3(57.41001, 0.05, -26.35302),
        107.52429,
        TrafficSign.SignType.SHARP_CURVE_RIGHT
    )


func create_bridge_warnings(root: Node3D) -> void:
    var center_x: float = RiverLayout.CENTER_X
    var crossing_z: float = RiverLayout.CROSSING_Z

    create_sign(
        root,
        Vector3(center_x - 25.0, 0.24, crossing_z + 4.5),
        -90.0,
        TrafficSign.SignType.NARROW_BRIDGE
    )

    create_sign(
        root,
        Vector3(center_x + 25.0, 0.24, crossing_z - 4.5),
        90.0,
        TrafficSign.SignType.NARROW_BRIDGE
    )


func batch_sign_regions(root: Node3D) -> void:
    const REGION_SIZE: float = 36.0

    var groups: Dictionary = {}

    for child in root.get_children():
        var sign_node := child as Node3D

        if sign_node == null:
            continue

        if sign_node.get_script() != TrafficSign:
            continue

        var region := Vector2i(
            floori(sign_node.position.x / REGION_SIZE),
            floori(sign_node.position.z / REGION_SIZE)
        )

        var sign_type := int(sign_node.get("sign_type"))

        for item in sign_node.get_children():
            var visual := item as MeshInstance3D

            if visual == null or visual.mesh == null:
                continue

            if visual.get_child_count() != 0:
                continue

            if visual.get_script() != null:
                continue

            if visual.mesh.get_surface_count() != 1:
                continue

            if visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
                continue

            var material := visual.get_active_material(0)

            if material == null:
                continue

            var kind: String = visual.mesh.get_class()

            if visual.mesh is CylinderMesh:
                var cylinder := visual.mesh as CylinderMesh

                kind += "_%s_%s_%s_%d" % [
                    cylinder.top_radius,
                    cylinder.bottom_radius,
                    cylinder.height,
                    cylinder.radial_segments
                ]

            elif visual.mesh is BoxMesh:
                var box := visual.mesh as BoxMesh
                kind += "_" + str(box.size)

            elif visual.mesh is QuadMesh:
                var quad := visual.mesh as QuadMesh
                kind += "_" + str(quad.size)

            elif visual.mesh is ArrayMesh:
                kind += "_Plate" + str(sign_type)

            else:
                continue

            var key: String = "%d_%d_%s_%d_%d" % [
                region.x,
                region.y,
                kind,
                material.get_instance_id(),
                visual.layers
            ]

            if not groups.has(key):
                groups[key] = []

            groups[key].append(visual)

    var original := 0
    var batches := 0

    for key in groups:
        var parts: Array = groups[key]

        if parts.size() < 2:
            continue

        var first := parts[0] as MeshInstance3D

        var multimesh := MultiMesh.new()
        multimesh.transform_format = MultiMesh.TRANSFORM_3D
        multimesh.mesh = first.mesh
        multimesh.instance_count = parts.size()

        for index in range(parts.size()):
            var visual := parts[index] as MeshInstance3D
            var sign_node := visual.get_parent() as Node3D

            multimesh.set_instance_transform(
                index,
                sign_node.transform * visual.transform
            )

        var batch := MultiMeshInstance3D.new()

        batch.name = "TrafficSignRegionBatch_" + str(batches)
        batch.multimesh = multimesh
        batch.material_override = first.get_active_material(0)
        batch.layers = first.layers

        batch.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        root.add_child(batch)

        for item in parts:
            var visual := item as MeshInstance3D

            visual.get_parent().remove_child(visual)
            visual.queue_free()

        original += parts.size()
        batches += 1

    print(
        "[TrafficSignRegionBatch] Original: ", original,
        " | Batches: ", batches,
        " | Saved: ", original - batches
    )
