extends Node3D

const CORPORATE_METAL = preload(
    "res://assets/materials/environment/corporate_metal.tres"
)

const CORPORATE_CONCRETE = preload(
    "res://assets/materials/environment/corporate_concrete.tres"
)

const CorporateFacade = preload(
    "res://scripts/environment/buildings/commercial/corporate_facade.gd"
)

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
    CorporateFacade.new().generate(self, Vector3.ZERO, WIDTH, DEPTH)
    create_rooftop()

    print("[Reconnaissance] Commercial building initialized")


func get_material(color: Color) -> StandardMaterial3D:
    if color == FRAME:
        return CORPORATE_METAL

    if color == CONCRETE or color == FLOOR_COLOR:
        return CORPORATE_CONCRETE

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
        Vector3(0, HEIGHT / 2.0 + 0.12, 5.85),
        Vector3(11.6, HEIGHT - 0.24, 0.3),
        CONCRETE
    )


func create_facade() -> void:
    for floor_index in range(1, FLOORS):
        var y := (
            float(floor_index) * FLOOR_HEIGHT
            + FLOOR_HEIGHT / 2.0 + 0.12
        )

        var window_color := DARK


        create_box(
            "FrontWindow",
            Vector3(0, y, -5.9),
            Vector3(11.6, FLOOR_HEIGHT - 0.24, 0.12),
            window_color
        )

        for side in [-1.0, 1.0]:
            create_box(
                "SideWindow",
                Vector3(side * 5.9, y, 0),
                Vector3(0.12, FLOOR_HEIGHT - 0.24, 11.6),
                window_color
            )

        for column in range(5):
            var offset := (
                float(column) - 2.0
            ) * 2.3

            create_box(
                "FrontWindowFrame",
                Vector3(offset, y, -6.0),
                Vector3(0.12, FLOOR_HEIGHT - 0.24, 0.15),
                FRAME,
                false
            )

            for side in [-1.0, 1.0]:
                create_box(
                    "SideWindowFrame",
                    Vector3(side * 6.0, y, offset),
                    Vector3(0.15, FLOOR_HEIGHT - 0.24, 0.12),
                    FRAME,
                    false
                )


func create_entrances() -> void:
    create_box(
        "GroundFloorFront",
        Vector3(0, 1.92, -5.85),
        Vector3(11.6, 3.36, 0.3),
        DARK
    )

    for side in [-1.0, 1.0]:
        create_box(
            "GroundFloorSide",
            Vector3(side * 5.85, 1.92, 0),
            Vector3(0.3, 3.36, 11.6),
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

    create_rooftop_exhaust(Vector3(-2.0, HEIGHT + 1.05, 2.5), 0.85)
    create_rooftop_exhaust(Vector3(0.0, HEIGHT + 1.05, 2.5), 1.05)
    create_electrical_panel()
    create_ventilation_ducts()
    enhance_rooftop_antenna()


func create_indicator(
    node_name: String,
    location: Vector3,
    dimensions: Vector3,
    color: Color
) -> MeshInstance3D:
    var visual := create_box(
        node_name, location, dimensions, color, false
    )

    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.emission_enabled = true
    material.emission = color
    material.emission_energy_multiplier = 1.5

    visual.material_override = material

    return visual


func create_electrical_panel() -> void:
    var center := Vector3(4.65, HEIGHT + 1.05, 2.5)

    create_box(
        "ElectricalCabinet",
        center,
        Vector3(0.65, 1.6, 1.05),
        FRAME
    )

    create_box(
        "ElectricalPanelDoor",
        center + Vector3(0.34, 0, 0),
        Vector3(0.04, 1.48, 0.95),
        DARK,
        false
    )

    create_box(
        "ElectricalPanelHandle",
        center + Vector3(0.39, -0.05, 0.35),
        Vector3(0.08, 0.25, 0.06),
        FRAME,
        false
    )

    for index in range(3):
        var color := Color("#36df85")
        if index == 2:
            color = Color("#edb43e")

        create_indicator(
            "ElectricalStatusIndicator",
            center + Vector3(
                0.37, 0.55, (float(index) - 1.0) * 0.22
            ),
            Vector3(0.025, 0.065, 0.065),
            color
        )

    var warning := Label3D.new()
    warning.name = "ElectricalWarning"
    warning.text = "RISCO ELÉTRICO"
    warning.font_size = 48
    warning.pixel_size = 0.0018
    warning.modulate = Color("#f1ca48")
    warning.outline_size = 4
    warning.position = center + Vector3(0.38, 0.15, 0)
    warning.rotation.y = PI / 2.0
    add_child(warning)

    for index in range(3):
        create_box(
            "ElectricalConduit",
            Vector3(
                4.2,
                HEIGHT + 0.32,
                2.25 + float(index) * 0.20
            ),
            Vector3(0.9, 0.09, 0.09),
            FRAME,
            false
        )


func create_ventilation_ducts() -> void:
    create_box(
        "MainVentilationDuct",
        Vector3(-0.6, HEIGHT + 0.58, 3.65),
        Vector3(4.2, 0.55, 0.65),
        FRAME
    )

    for x in [-2.0, 0.0]:
        create_box(
            "VentilationConnector",
            Vector3(x, HEIGHT + 0.58, 3.15),
            Vector3(0.65, 0.55, 0.75),
            FRAME
        )

    for index in range(6):
        create_box(
            "DuctJoint",
            Vector3(
                -2.35 + float(index) * 0.70,
                HEIGHT + 0.58,
                3.65
            ),
            Vector3(0.045, 0.59, 0.69),
            DARK,
            false
        )

    for x in [-2.0, -0.5, 1.0]:
        create_box(
            "DuctSupport",
            Vector3(x, HEIGHT + 0.30, 3.65),
            Vector3(0.15, 0.12, 0.80),
            FRAME,
            false
        )


func enhance_rooftop_antenna() -> void:
    for y in [1.1, 1.8, 2.5]:
        create_box(
            "AntennaCrossElement",
            Vector3(-3.0, HEIGHT + y, -3.0),
            Vector3(0.07, 0.07, 1.2),
            FRAME,
            false
        )

    create_box(
        "DirectionalAntenna",
        Vector3(-2.72, HEIGHT + 2.6, -3.0),
        Vector3(0.16, 0.85, 0.42),
        FRAME,
        false
    )

    create_box(
        "AntennaReceiver",
        Vector3(-2.5, HEIGHT + 2.6, -3.0),
        Vector3(0.28, 0.10, 0.10),
        DARK,
        false
    )

    create_box(
        "AntennaCable",
        Vector3(-2.9, HEIGHT + 1.45, -2.9),
        Vector3(0.035, 2.4, 0.035),
        DARK,
        false
    )

    var beacon := create_indicator(
        "AntennaBeacon",
        Vector3(-3.0, HEIGHT + 3.68, -3.0),
        Vector3(0.18, 0.16, 0.18),
        Color("#ff3030")
    )

    var tween := create_tween().set_loops()
    tween.tween_callback(beacon.show)
    tween.tween_interval(0.35)
    tween.tween_callback(beacon.hide)
    tween.tween_interval(1.15)


func create_rooftop_exhaust(
    location: Vector3,
    rotation_duration: float
) -> void:
    var assembly := Node3D.new()
    assembly.name = "RooftopExhaust"
    add_child(assembly)
    assembly.position = location

    var housing := MeshInstance3D.new()
    var housing_mesh := CylinderMesh.new()
    housing_mesh.top_radius = 0.54
    housing_mesh.bottom_radius = 0.54
    housing_mesh.height = 0.08
    housing_mesh.radial_segments = 24
    housing_mesh.material = get_material(DARK)

    housing.mesh = housing_mesh
    housing.position.y = 0.04
    housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    assembly.add_child(housing)

    var rim := MeshInstance3D.new()
    var rim_mesh := TorusMesh.new()
    rim_mesh.inner_radius = 0.46
    rim_mesh.outer_radius = 0.54
    rim_mesh.rings = 24
    rim_mesh.ring_segments = 8
    rim_mesh.material = CORPORATE_METAL

    rim.mesh = rim_mesh
    rim.position.y = 0.13
    rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    assembly.add_child(rim)

    var rotor := Node3D.new()
    rotor.name = "ExhaustRotor"
    assembly.add_child(rotor)
    rotor.position.y = 0.12

    var blade_mesh := BoxMesh.new()
    blade_mesh.size = Vector3(0.10, 0.035, 0.30)
    blade_mesh.material = get_material(Color("#a5adb2"))

    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    for index in range(6):
        var angle := float(index) * TAU / 6.0
        var basis := Basis(Vector3.UP, angle)
        var offset := basis * Vector3(0, 0, 0.26)

        surface.append_from(
            blade_mesh,
            0,
            Transform3D(basis, offset)
        )

    surface.set_material(blade_mesh.material)

    var blades := MeshInstance3D.new()
    blades.mesh = surface.commit()
    blades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    rotor.add_child(blades)

    var hub := MeshInstance3D.new()
    var hub_mesh := CylinderMesh.new()
    hub_mesh.top_radius = 0.12
    hub_mesh.bottom_radius = 0.12
    hub_mesh.height = 0.08
    hub_mesh.radial_segments = 16
    hub_mesh.material = CORPORATE_METAL

    hub.mesh = hub_mesh
    hub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    rotor.add_child(hub)

    var tween := rotor.create_tween().set_loops()
    tween.tween_property(
        rotor,
        "rotation:y",
        TAU,
        rotation_duration
    ).from(0.0).set_trans(Tween.TRANS_LINEAR)
