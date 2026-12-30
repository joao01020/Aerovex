extends RefCounted

const TrafficLight = preload(
    "res://scripts/environment/infrastructure/traffic_light.gd"
)

const TrafficController = preload(
    "res://scripts/environment/infrastructure/traffic_controller.gd"
)


func generate(city: Node3D) -> void:
    var root := Node3D.new()
    root.name = "TrafficLights"
    city.add_child(root)

    var count := 0
    var pedestrian_count := 0

    for x in [-18.0, 18.0]:
        for z in [-18.0, 18.0]:
            var controller := TrafficController.new()
            controller.name = "Intersection_%d" % count
            controller.position = Vector3(x, 0.2, z)

            root.add_child(controller)

            create_signal(
                controller,
                Vector3(4.7, 0, -7.4),
                0.0,
                0
            )

            create_signal(
                controller,
                Vector3(-4.7, 0, 7.4),
                180.0,
                0
            )

            create_signal(
                controller,
                Vector3(-7.4, 0, -4.7),
                90.0,
                1
            )

            create_signal(
                controller,
                Vector3(7.4, 0, 4.7),
                -90.0,
                1
            )


            for side in [-1.0, 1.0]:
                create_pedestrian(
                    controller,
                    Vector3(side * 4.4, 0, -5.7),
                    90.0 * side,
                    1
                )

                create_pedestrian(
                    controller,
                    Vector3(side * 4.4, 0, 5.7),
                    90.0 * side,
                    1
                )

                create_pedestrian(
                    controller,
                    Vector3(-5.7, 0, side * 4.4),
                    0.0 if side > 0 else 180.0,
                    0
                )

                pedestrian_count += 3

                if x < 0.0:
                    create_pedestrian(
                        controller,
                        Vector3(5.7, 0, side * 4.4),
                        0.0 if side > 0 else 180.0,
                        0
                    )

                    pedestrian_count += 1

            if "--enable-intersection-batching" in OS.get_cmdline_user_args():
                batch_static_geometry(controller)

            count += 1


    print(
        "[TrafficLights] Intersections: ", count,
        " | Signals: ", count * 4,
        " | Pedestrian signals: ", pedestrian_count
    )


func create_signal(
    controller: Node3D,
    location: Vector3,
    heading: float,
    axis: int
) -> void:
    var signal_node := TrafficLight.new()

    signal_node.position = location
    signal_node.rotation_degrees.y = heading

    controller.add_child(signal_node)
    controller.register_signal(signal_node, axis)


func create_pedestrian(
    controller: Node3D,
    location: Vector3,
    heading: float,
    axis: int
) -> void:
    var signal_node := preload(
        "res://scripts/environment/infrastructure/pedestrian_light.gd"
    ).new()

    signal_node.position = location
    signal_node.rotation_degrees.y = heading

    controller.add_child(signal_node)
    controller.register_pedestrian(signal_node, axis)


func batch_static_geometry(controller: Node3D) -> void:
    var groups: Dictionary = {}

    for signal_node in controller.get_children():
        if not signal_node is Node3D:
            continue

        for child in signal_node.get_children():
            var visual := child as MeshInstance3D

            if visual == null or visual.mesh == null:
                continue

            if visual.get_child_count() != 0:
                continue

            var material := visual.material_override

            if material == null:
                continue

            var static_materials: Dictionary = signal_node.shared_materials

            if material != static_materials.get("metal") and material != static_materials.get("housing"):
                continue

            if not groups.has(material):
                groups[material] = []

            groups[material].append(visual)

    var removed := 0
    var batches := 0

    for material in groups:
        var parts: Array = groups[material]

        if parts.size() < 2:
            continue

        var tool := SurfaceTool.new()
        tool.begin(Mesh.PRIMITIVE_TRIANGLES)

        for part in parts:
            var visual := part as MeshInstance3D

            var local_pose := (
                controller.global_transform.affine_inverse()
                * visual.global_transform
            )

            tool.append_from(visual.mesh, 0, local_pose)

        var mesh := tool.commit()

        if mesh == null:
            continue

        var merged := MeshInstance3D.new()
        merged.name = "IntersectionStaticBatch"
        merged.mesh = mesh
        merged.material_override = material
        merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

        controller.add_child(merged, true)

        for part in parts:
            part.get_parent().remove_child(part)
            part.queue_free()

        removed += parts.size() - 1
        batches += 1

    print(
        "[IntersectionBatch] ", controller.name,
        " | Batches: ", batches,
        " | Visuals removed: ", removed
    )
