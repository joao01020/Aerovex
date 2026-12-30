extends "res://scripts/environment/laboratory/laboratory_research.gd"

signal power_changed(enabled: bool)

var powered := true
var indicators: MultiMeshInstance3D


func _ready() -> void:
    materials["yellow"] = create_material("#c5a02e")
    materials["dark"] = create_material("#252b30")
    materials["metal"] = create_material("#68747c")
    materials["indicator"] = create_material("#39db78", true)

    collision_body = StaticBody3D.new()
    collision_body.name = "PowerCollision"
    add_child(collision_body)

    create_generator(
        Vector3(0.0, Layout.UNDERGROUND_HEIGHT, -10.7)
    )

    create_batches()

    indicators = get_node_or_null(
        "ResearchBatch_indicator"
    ) as MultiMeshInstance3D

    print("[LaboratoryPower] Generator initialized.")


func create_generator(base: Vector3) -> void:
    # Structural base.
    add_instance(
        "dark",
        base + Vector3(0, 0.15, 0),
        Vector3(3.2, 0.3, 1.6)
    )

    # Generator enclosure.
    add_instance(
        "yellow",
        base + Vector3(0, 1.15, 0),
        Vector3(3.0, 1.7, 1.4)
    )

    # Ventilation panel.
    add_instance(
        "dark",
        base + Vector3(-0.7, 1.15, 0.72),
        Vector3(1.2, 1.2, 0.04)
    )

    for i in range(10):
        add_instance(
            "metal",
            base + Vector3(
                -0.7,
                0.65 + float(i) * 0.11,
                0.75
            ),
            Vector3(1.05, 0.035, 0.025)
        )

    # Electrical control panel.
    add_instance(
        "dark",
        base + Vector3(0.85, 1.35, 0.73),
        Vector3(0.8, 0.8, 0.06)
    )

    for i in range(3):
        add_instance(
            "indicator",
            base + Vector3(
                0.65 + float(i) * 0.20,
                1.55,
                0.77
            ),
            Vector3(0.07, 0.07, 0.025)
        )

    # Exhaust.
    add_instance(
        "metal",
        base + Vector3(-1.0, 2.25, 0),
        Vector3(0.18, 0.5, 0.18)
    )

    add_collision(
        base + Vector3(0, 1.0, 0),
        Vector3(3.2, 2.0, 1.6)
    )


func set_power(enabled: bool) -> void:
    if powered == enabled:
        return

    powered = enabled

    if is_instance_valid(indicators):
        indicators.visible = enabled

    power_changed.emit(powered)

    print("[LaboratoryPower] Powered: ", powered)


func is_powered() -> bool:
    return powered
