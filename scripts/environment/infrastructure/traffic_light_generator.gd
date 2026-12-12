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
