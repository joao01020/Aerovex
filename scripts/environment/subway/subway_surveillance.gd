extends Node3D

const SecurityCamera = preload(
    "res://scripts/environment/props/security_camera.gd"
)

var cameras: Array[SecurityCamera] = []


func initialize(station: Node3D, service: Node) -> void:
    if not is_instance_valid(station):
        return

    if not is_instance_valid(service):
        return

    var locations := [
        station.get_node_or_null("Entrance"),
        station.get_node_or_null("TicketHall"),
        station.get_node_or_null("Platform"),
        station.get_node_or_null("Platform")
    ]

    var positions: Array[Vector3] = [
        Vector3(1.78, 2.1, -6.0),
        Vector3(0.0, -0.61, 6.0),
        Vector3(0.0, -5.01, 30.0),
        Vector3(0.0, -5.01, 55.0)
    ]

    var headings: Array[float] = [
        90.0,
        180.0,
        180.0,
        0.0
    ]

    # Entrance camera removed.
    # Preserve the original IDs of the remaining cameras.
    for index in range(1, locations.size()):
        var parent = locations[index]

        if not is_instance_valid(parent):
            continue

        var camera := SecurityCamera.new()

        camera.device_id = "subway-camera-%03d" % (index + 1)
        camera.name = "SubwayCamera%d" % (index + 1)

        camera.camera_type = (
            SecurityCamera.CameraType.BULLET
            if index == 0
            else SecurityCamera.CameraType.DOME
        )

        camera.automatic_scan = false

        camera.position = positions[index]
        camera.rotation_degrees.y = headings[index]
        camera.detection_range = 12.0
        camera.field_of_view = 75.0


        parent.add_child(camera)

        if service.register_camera(camera, 8.0, true):
            cameras.append(camera)
        else:
            camera.queue_free()

    print("[SubwaySurveillance] Registered: ", cameras.size())


func get_camera_count() -> int:
    return cameras.size()
