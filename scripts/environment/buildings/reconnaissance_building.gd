extends Node3D

const WIDTH: float = 12.0
const DEPTH: float = 12.0
const FLOOR_HEIGHT: float = 3.6
const FLOORS: int = 5
const HEIGHT: float = FLOOR_HEIGHT * FLOORS

const CONCRETE := Color("#89949c")
const FRAME := Color("#56636c")
const DARK := Color("#26343e")
const GLASS := Color(0.25, 0.43, 0.55, 0.22)
const FLOOR_COLOR := Color("#777d82")

var materials: Dictionary = {}


func _ready() -> void:
    create_structure()
    create_facade()
    create_entrances()
    create_rooftop()

    print("[Reconnaissance] Commercial building initialized")


func get_material(color: Color) -> StandardMaterial3D:
    if materials.has(color):
        return materials[color]

    var material := StandardMaterial3D.new()

    material.albedo_color = color
    material.roughness = 0.85

    if color.a < 1.0:
        material.transparency = (
            BaseMaterial3D.TRANSPARENCY_ALPHA
        )

    materials[color] = material

    return material


func create_box(
    node_name: String,
    location: Vector3,
    dimensions: Vector3,
    color: Color,
    collision: bool = true
) -> MeshInstance3D:
    var visual := MeshInstance3D.new()

    visual.name = node_name

    var mesh := BoxMesh.new()
    mesh.size = dimensions
    mesh.material = get_material(color)

    visual.mesh = mesh

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)

    visual.position = location

    if collision:
        var body := StaticBody3D.new()
        visual.add_child(body)

        var shape := BoxShape3D.new()
        shape.size = dimensions

        var collider := CollisionShape3D.new()
        collider.shape = shape

        body.add_child(collider)

    return visual


func create_structure() -> void:
    for floor_index in range(FLOORS + 1):
        var y := float(floor_index) * FLOOR_HEIGHT

        create_box(
            "FloorSlab",
            Vector3(0, y + 0.12, 0),
            Vector3(WIDTH, 0.24, DEPTH),
            FLOOR_COLOR
        )

    for x in [-5.8, 5.8]:
        for z in [-5.8, 5.8]:
            create_box(
                "StructuralColumn",
                Vector3(x, HEIGHT / 2.0, z),
                Vector3(0.4, HEIGHT, 0.4),
                CONCRETE
            )

    create_box(
        "RearWall",
        Vector3(0, HEIGHT / 2.0, 5.85),
        Vector3(11.6, HEIGHT, 0.3),
        CONCRETE
    )


func create_facade() -> void:
    for floor_index in range(1, FLOORS):
        var y := (
            float(floor_index) * FLOOR_HEIGHT
            + FLOOR_HEIGHT / 2.0
        )

        var window_color := DARK


        create_box(
            "FrontWindow",
            Vector3(0, y, -5.9),
            Vector3(11.6, 3.0, 0.12),
            window_color
        )

        for side in [-1.0, 1.0]:
            create_box(
                "SideWindow",
                Vector3(side * 5.9, y, 0),
                Vector3(0.12, 3.0, 11.6),
                window_color
            )

        for column in range(5):
            var offset := (
                float(column) - 2.0
            ) * 2.3

            create_box(
                "FrontWindowFrame",
                Vector3(offset, y, -6.0),
                Vector3(0.12, 3.0, 0.15),
                FRAME,
                false
            )

            for side in [-1.0, 1.0]:
                create_box(
                    "SideWindowFrame",
                    Vector3(side * 6.0, y, offset),
                    Vector3(0.15, 3.0, 0.12),
                    FRAME,
                    false
                )


func create_entrances() -> void:
    create_box(
        "GroundFloorFront",
        Vector3(0, 1.8, -5.85),
        Vector3(11.6, 3.6, 0.3),
        DARK
    )

    for side in [-1.0, 1.0]:
        create_box(
            "GroundFloorSide",
            Vector3(side * 5.85, 1.8, 0),
            Vector3(0.3, 3.6, 11.6),
            CONCRETE
        )

    create_box(
        "MainEntrance",
        Vector3(0, 1.5, -6.04),
        Vector3(2.6, 2.8, 0.08),
        Color("#182a36"),
        false
    )

    create_box(
        "EntranceCanopy",
        Vector3(0, 3.2, -6.25),
        Vector3(4.0, 0.2, 0.5),
        FRAME
    )

    create_box(
        "SideEntrance",
        Vector3(-6.04, 1.4, 2.5),
        Vector3(0.08, 2.6, 1.8),
        DARK,
        false
    )


func create_rooftop() -> void:
    for side in [-1.0, 1.0]:
        create_box(
            "RoofParapet",
            Vector3(0, HEIGHT + 0.55, side * 5.85),
            Vector3(12.0, 0.7, 0.3),
            CONCRETE
        )

        create_box(
            "RoofParapet",
            Vector3(side * 5.85, HEIGHT + 0.55, 0),
            Vector3(0.3, 0.7, 11.4),
            CONCRETE
        )

    create_box(
        "EquipmentRoom",
        Vector3(2.5, HEIGHT + 1.3, 2.5),
        Vector3(2.5, 2.2, 2.5),
        CONCRETE
    )

    for x in [-2.0, 0.0]:
        create_box(
            "VentilationUnit",
            Vector3(x, HEIGHT + 0.65, 2.5),
            Vector3(1.4, 0.8, 1.2),
            FRAME
        )

    create_box(
        "AntennaBase",
        Vector3(-3.0, HEIGHT + 0.4, -3.0),
        Vector3(0.8, 0.4, 0.8),
        CONCRETE
    )

    create_box(
        "AntennaMast",
        Vector3(-3.0, HEIGHT + 2.0, -3.0),
        Vector3(0.12, 3.2, 0.12),
        FRAME
    )

    for y in [2.2, 3.1]:
        create_box(
            "AntennaElement",
            Vector3(-3.0, HEIGHT + y, -3.0),
            Vector3(1.6, 0.08, 0.08),
            FRAME,
            false
        )
