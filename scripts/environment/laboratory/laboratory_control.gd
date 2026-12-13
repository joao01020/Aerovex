extends "res://scripts/environment/laboratory/laboratory_research.gd"


func _ready() -> void:
    create_materials()

    collision_body = StaticBody3D.new()
    collision_body.name = "ControlCollision"
    add_child(collision_body)

    create_monitor_wall()

    for i in range(3):
        create_operator_station(
            Vector3(
                -5.0 + float(i) * 5.0,
                Layout.UNDERGROUND_HEIGHT,
                9.0
            )
        )

    create_batches()

    print("[LaboratoryControl] Stations: 3")
    print("[LaboratoryControl] Wall monitors: 6")
    print("[LaboratoryControl] Material batches: ",
        batches.size())


func create_monitor_wall() -> void:
    var base := Vector3(
        0,
        Layout.UNDERGROUND_HEIGHT,
        11.45
    )

    # Shared monitor support.
    add_instance(
        "metal",
        base + Vector3(0, 2.3, 0),
        Vector3(9.5, 2.5, 0.3)
    )

    for row in range(2):
        for column in range(3):
            var center := base + Vector3(
                -3.0 + float(column) * 3.0,
                1.7 + float(row) * 1.2,
                -0.2
            )

            add_instance(
                "dark",
                center,
                Vector3(2.85, 1.10, 0.12)
            )

            add_instance(
                "screen",
                center + Vector3(0, 0, -0.07),
                Vector3(2.68, 0.94, 0.01)
            )

            add_instance(
                "indicator",
                center + Vector3(1.25, -0.51, -0.07),
                Vector3(0.04, 0.025, 0.01)
            )

    add_collision(
        base + Vector3(0, 2.3, 0),
        Vector3(9.5, 2.5, 0.4)
    )


func create_operator_station(base: Vector3) -> void:
    # Desk.
    add_instance(
        "surface",
        base + Vector3(0, 0.95, 0),
        Vector3(2.6, 0.10, 1.0)
    )

    for side in [-1.0, 1.0]:
        add_instance(
            "metal",
            base + Vector3(side * 1.1, 0.45, 0),
            Vector3(0.25, 0.9, 0.85)
        )

    # Operator monitors.
    for side in [-1.0, 1.0]:
        var center := base + Vector3(
            side * 0.48,
            1.48,
            0.25
        )

        add_instance(
            "dark",
            center,
            Vector3(0.82, 0.48, 0.09)
        )

        add_instance(
            "screen",
            center + Vector3(0, 0, -0.055),
            Vector3(0.74, 0.40, 0.01)
        )

        add_instance(
            "metal",
            center + Vector3(0, -0.34, 0),
            Vector3(0.08, 0.22, 0.08)
        )

    # Keyboard.
    add_instance(
        "dark",
        base + Vector3(0, 1.02, -0.25),
        Vector3(0.65, 0.035, 0.20)
    )

    # Security controls.
    for i in range(4):
        add_instance(
            "indicator",
            base + Vector3(
                0.80 + float(i) * 0.09,
                1.02,
                -0.25
            ),
            Vector3(0.04, 0.035, 0.04)
        )

    # Chair.
    var chair := base + Vector3(0, 0, -1.25)

    add_instance(
        "dark",
        chair + Vector3(0, 0.48, 0),
        Vector3(0.60, 0.12, 0.60)
    )

    add_instance(
        "dark",
        chair + Vector3(0, 0.85, -0.28),
        Vector3(0.60, 0.70, 0.10)
    )

    add_instance(
        "metal",
        chair + Vector3(0, 0.23, 0),
        Vector3(0.12, 0.46, 0.12)
    )

    add_instance(
        "metal",
        chair + Vector3(0, 0.05, 0),
        Vector3(0.65, 0.10, 0.65)
    )

    add_collision(
        base + Vector3(0, 0.5, 0),
        Vector3(2.6, 1.0, 1.0)
    )

    add_collision(
        chair + Vector3(0, 0.6, 0),
        Vector3(0.65, 1.2, 0.65)
    )
