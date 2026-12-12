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

    for z in [-42.0, -30.0, 30.0, 42.0]:
        create_sign(
            root,
            Vector3(-49.5, 0.2, z),
            180.0,
            TrafficSign.SignType.NO_PARKING
        )

        create_sign(
            root,
            Vector3(-58.5, 0.2, z),
            0.0,
            TrafficSign.SignType.NO_PARKING
        )

    for z in [-54.0, -18.0, 18.0, 54.0]:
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

        create_sign(
            root,
            Vector3(-49.5, 0.2, z - 10.0),
            180.0,
            TrafficSign.SignType.PEDESTRIAN_CROSSING
        )

        create_sign(
            root,
            Vector3(-58.5, 0.2, z + 10.0),
            0.0,
            TrafficSign.SignType.PEDESTRIAN_CROSSING
        )

    create_residential_warnings(root)
    create_bridge_warnings(root)

    print("[TrafficSigns] Signs generated: ", root.get_child_count())


func create_sign(
    root: Node3D,
    location: Vector3,
    heading: float,
    type: int
) -> void:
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
