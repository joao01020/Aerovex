extends Node3D

const AerovexFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

const WALL := Color("#b9bcb8")
const FLOOR := Color("#777b80")
const ROOF := Color("#343b42")
const FRAME := Color("#333b43")
const WOOD := Color("#806b53")
const METAL := Color("#414950")

var materials: Dictionary = {}

var interior_visual_ids: Array[int] = []

const INTERIOR_RENDER_DISTANCE := 20.0
const INTERIOR_RENDER_MARGIN := 3.0

signal startup_residence_finished
var startup_residence_complete := false
var startup_incremental := false

func _startup_yield() -> void:
    if startup_incremental:
        await get_tree().process_frame


func _ready() -> void:
    var startup := get_node_or_null("/root/StartupController")
    startup_incremental = startup != null and bool(startup.call("use_incremental_startup"))
    create_structure()
    await _startup_yield()
    var previous_visuals: Dictionary = {}

    for visual in find_children("*", "GeometryInstance3D", true, false):
        previous_visuals[visual.get_instance_id()] = true

    create_furniture()
    await _startup_yield()
    await _startup_yield()

    for visual in find_children("*", "GeometryInstance3D", true, false):
        var identifier := visual.get_instance_id()

        if not previous_visuals.has(identifier):
            interior_visual_ids.append(identifier)
    create_entrance_door()
    await _startup_yield()
    create_electrical_system()
    await _startup_yield()

    if "--disable-static-mesh-batching" not in OS.get_cmdline_user_args():
        var batcher = preload(
            "res://scripts/environment/optimization/static_mesh_batcher.gd"
        )

        var removed: int = batcher.merge_children(self)

        print("[Residence] Visuals removed: ", removed)
        await _startup_yield()

    if "--disable-residence-furniture-batching" not in OS.get_cmdline_user_args():
        batch_static_furniture()

    apply_interior_render_ranges()

    call_deferred("setup_residence_presence")

    print("[Residence] Initialized")
    startup_residence_complete = true
    startup_residence_finished.emit()


func create_structure() -> void:
    const FOUNDATION_EXTENSION := 0.23

    # Extend the floor downward without changing its surface height.
    var floor_visual := box(
        "Floor",
        Vector3(0, 0.05 - FOUNDATION_EXTENSION * 0.5, 0),
        Vector3(10, 0.1 + FOUNDATION_EXTENSION, 8),
        FLOOR
    )

    floor_visual.material_override = preload(
        "res://assets/materials/environment/interior_floor.tres"
    )

    box("RearWall", Vector3(0, 1.6, -3.9),
        Vector3(10, 3, 0.2), WALL)

    for side in [-1.0, 1.0]:
        box("SideWall",
            Vector3(side * 4.9, 1.6, 0),
            Vector3(0.2, 3, 8), WALL)

        box("FrontInner",
            Vector3(side * 1.3, 1.6, 3.9),
            Vector3(1, 3, 0.2), WALL)

        box("FrontOuter",
            Vector3(side * 4.4, 1.6, 3.9),
            Vector3(1.2, 3, 0.2), WALL)

        # The bed and light switch are on the positive-X side.
        # Close only that window with a continuous solid wall.
        if side > 0.0:
            box("BedroomFrontWall",
                Vector3(side * 2.8, 1.6, 3.9),
                Vector3(2, 3, 0.2), WALL)
            create_bedroom_tv(side * 2.8)
            continue

        box("WindowBase",
            Vector3(side * 2.8, 0.6, 3.9),
            Vector3(2, 1, 0.2), WALL)

        box("WindowHeader",
            Vector3(side * 2.8, 2.7, 3.9),
            Vector3(2, 0.8, 0.2), WALL)

        create_window(side * 2.8)

    box("DoorHeader",
        Vector3(0, 2.7, 3.9),
        Vector3(1.6, 0.8, 0.2), WALL)

    box("Roof",
        Vector3(0, 3.25, 0),
        Vector3(10.4, 0.3, 8.4), ROOF)

    box("Entrance",
        Vector3(0, 0.05 - FOUNDATION_EXTENSION * 0.5, 4.5),
        Vector3(2.4, 0.1 + FOUNDATION_EXTENSION, 1.2),
        FLOOR)


func create_bedroom_tv(x: float) -> void:
    # Interior faces negative Z. The original wall's inside plane is Z = 3.8.
    # Approximately 65-inch, 16:9 panel, powered on at startup.
    var tv := StaticBody3D.new()
    tv.set_script(preload("res://scripts/interaction/interactive_tv.gd"))
    tv.name = "BedroomTV"
    tv.position = Vector3(x, 1.7, 3.73)
    add_child(tv)

    var housing := StandardMaterial3D.new()
    housing.albedo_color = Color("#17191c")
    housing.roughness = 0.55

    var screen_material := StandardMaterial3D.new()
    screen_material.albedo_color = Color("#080d12")
    screen_material.roughness = 0.30
    screen_material.metallic = 0.12

    # Wall bracket: small visible gap behind a thin housing.
    add_tv_part(tv, "WallMount", Vector3(0, 0, 0.045),
        Vector3(0.28, 0.24, 0.05), housing)
    add_tv_part(tv, "Housing", Vector3.ZERO,
        Vector3(1.46, 0.84, 0.055), housing)
    add_tv_part(tv, "Screen", Vector3(0, 0.008, -0.030),
        Vector3(1.42, 0.799, 0.005), screen_material)

    # One simple collision; prepared for a future interaction script.
    var shape := BoxShape3D.new()
    shape.size = Vector3(1.46, 0.84, 0.065)
    var collision := CollisionShape3D.new()
    collision.shape = shape
    tv.add_child(collision)

    var tv_batcher = preload(
        "res://scripts/environment/optimization/static_mesh_batcher.gd"
    )

    if "--disable-static-mesh-batching" not in OS.get_cmdline_user_args():
        # Keep the interactive screen independent.
        var screen := tv.get_node("Screen") as MeshInstance3D
        screen.hide()
        tv_batcher.merge_children(tv)
        screen.show()

    tv.call("set_power", true)

    print("[Residence] Bedroom television mounted.")


func add_tv_part(
    parent: Node3D,
    part_name: String,
    center: Vector3,
    dimensions: Vector3,
    material: StandardMaterial3D
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = dimensions

    var visual := MeshInstance3D.new()
    visual.name = part_name
    visual.mesh = mesh
    visual.position = center
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(visual)


func create_window(x: float) -> void:
    var glass := box(
        "Window",
        Vector3(x, 1.7, 3.9),
        Vector3(2, 1.2, 0.04),
        Color("#a8c9df")
    )

    var material := StandardMaterial3D.new()
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.albedo_color = Color(0.55, 0.75, 0.85, 0.25)
    material.roughness = 0.2

    glass.material_override = material

    box("WindowFrame",
        Vector3(x, 1.7, 3.9),
        Vector3(0.06, 1.2, 0.22),
        FRAME, false)


func create_furniture() -> void:
    var computer := Vector3(-3, 0, -2.7)
    var workbench := Vector3(3, 0, -2.7)

    create_table(computer, 2.6, 0.9)
    create_table(workbench, 2.6, 1.1)

    if (
        AerovexFeatures.enabled("drone-charging-station")
        and AerovexFeatures.enabled("drone-telemetry")
    ):
        var charger := preload(
            "res://scripts/buildings/props/drone_charging_station.gd"
        ).new()

        charger.name = "DroneChargingStation"

        charger.position = (
            workbench + Vector3(0.98, 0.912, 0.32)
        )

        add_child(charger)

    var monitor := box("Monitor",
        computer + Vector3(0, 1.32, -0.25),
        Vector3(0.85, 0.48, 0.09), FRAME, false)

    var computer_body := AnimatableBody3D.new()

    computer_body.name = "InteractiveComputer"

    computer_body.set_script(
        preload(
            "res://scripts/interaction/interactive_computer.gd"
        )
    )

    var computer_collider := CollisionShape3D.new()
    var computer_shape := BoxShape3D.new()

    computer_shape.size = Vector3(0.85, 0.48, 0.09)
    computer_collider.shape = computer_shape

    computer_body.add_child(computer_collider)
    monitor.add_child(computer_body)

    var screen := box(
        "Screen",
        computer + Vector3(0, 1.32, -0.198),
        Vector3(0.77, 0.4, 0.01),
        Color("#18384a"), false
    )

    var screen_material := StandardMaterial3D.new()
    screen_material.albedo_color = Color("#18384a")
    screen_material.emission_enabled = true
    screen_material.emission = Color("#28556c")
    screen.material_override = screen_material

    box("MonitorStand",
        computer + Vector3(0, 1.0, -0.25),
        Vector3(0.08, 0.2, 0.08), METAL)

    box("Keyboard",
        computer + Vector3(0, 0.94, 0.2),
        Vector3(0.5, 0.04, 0.18), FRAME, false)

    box("ComputerCase",
        computer + Vector3(1, 1.17, -0.1),
        Vector3(0.24, 0.5, 0.45), FRAME)

    box("WorkbenchMat",
        workbench + Vector3(0, 0.92, 0),
        Vector3(1.5, 0.02, 0.75),
        Color("#315f50"), false)

    var power_supply := box("PowerSupply",
        workbench + Vector3(-0.95, 1.06, -0.3),
        Vector3(0.45, 0.3, 0.4), METAL)

    var power_supply_material := StandardMaterial3D.new()
    power_supply_material.albedo_texture = preload(
        "res://assets/textures/drone/plastic/Plastic012A_1K-JPG_Color.jpg"
    )
    power_supply_material.albedo_color = Color("#858585")
    power_supply_material.roughness = 0.85
    power_supply_material.texture_filter = (
        BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    )

    power_supply.material_override = power_supply_material

    preload(
        "res://scripts/buildings/props/electronics_workbench.gd"
    ).new().generate(self, computer, workbench)

    box("PrimaryMonitorBase",
        computer + Vector3(0, 0.935, -0.25),
        Vector3(0.30, 0.05, 0.23), FRAME, false)

    preload(
        "res://scripts/buildings/props/workshop_furniture.gd"
    ).new().generate(self, computer, workbench)

    preload(
        "res://scripts/buildings/props/computer_details.gd"
    ).new().generate(self, computer)

    preload(
        "res://scripts/buildings/props/workstation_cables.gd"
    ).new().generate(self, computer)

    preload(
        "res://scripts/buildings/props/investigation_board.gd"
    ).new().generate(
        self,
        Vector3(0.0, 1.95, -3.775)
    )

    create_storage()
    create_bed()
    create_bedroom_radio()


func create_storage() -> void:
    var origin := Vector3(-4.25, 0, 0.5)

    for y in [0.3, 0.9, 1.5, 2.1]:
        var shelf := box("Shelf",
            origin + Vector3(0, y, 0),
            Vector3(0.7, 0.08, 2.2), WOOD)
        shelf.set_meta(
            "residence_static_group", "Shelves"
        )

    for x in [-0.3, 0.3]:
        for z in [-1.05, 1.05]:
            var support := box("ShelfSupport",
                origin + Vector3(x, 1.15, z),
                Vector3(0.06, 2.1, 0.06), METAL)
            support.set_meta(
                "residence_static_group", "ShelfSupports"
            )

    preload(
        "res://scripts/buildings/props/storage_boxes.gd"
    ).new().generate(self, origin)


func create_bed() -> void:
    var origin := Vector3(3.8, 0, 1.6)

    var frame := box("BedFrame",
        origin + Vector3(0, 0.30, 0),
        Vector3(1.5, 0.20, 2.3), WOOD)

    frame.material_override = preload(
        "res://assets/materials/environment/furniture_wood.tres"
    )

    var mattress := box("Mattress",
        origin + Vector3(0, 0.49, 0),
        Vector3(1.4, 0.2, 2.2),
        Color("#c8cbd0"))

    var bed_body := mattress.get_child(0) as StaticBody3D
    bed_body.name = "InteractiveBed"

    bed_body.set_script(
        preload("res://scripts/interaction/interactive_bed.gd")
    )

    # Explicitly initialize the procedural bed marker.
    bed_body.call_deferred("_install_interaction_point")


    preload(
        "res://scripts/buildings/props/bed_details.gd"
    ).new().generate(self, origin, mattress)


func create_bedroom_radio() -> void:
    # Bed head is at local Z ~0.47. Put a small table just to its left.
    # Leave the bed and central walkway clear.
    var cabinet := box("RadioSideTable", Vector3(2.69, 0.39, 0.55),
        Vector3(0.50, 0.58, 0.44), WOOD)
    cabinet.material_override = preload(
        "res://assets/materials/environment/furniture_wood.tres"
    )

    var radio := StaticBody3D.new()
    radio.set_script(preload("res://scripts/interaction/interactive_radio.gd"))
    radio.name = "BedroomRadio"
    radio.position = Vector3(2.69, 0.765, 0.55)
    radio.rotation.y = -PI * 0.5
    add_child(radio)

    var plastic := StandardMaterial3D.new()
    plastic.albedo_color = Color("#262b30")
    plastic.roughness = 0.72

    var grille := StandardMaterial3D.new()
    grille.albedo_color = Color("#161b20")
    grille.roughness = 0.84

    var metal := StandardMaterial3D.new()
    metal.albedo_color = Color("#9aa0a4")
    metal.metallic = 0.55
    metal.roughness = 0.44

    var display := StandardMaterial3D.new()
    display.albedo_color = Color("#202b2e")
    display.roughness = 0.35

    add_tv_part(radio, "Housing", Vector3.ZERO,
        Vector3(0.32, 0.17, 0.13), plastic)
    add_tv_part(radio, "SpeakerPanel", Vector3(-0.077, 0.0, 0.066),
        Vector3(0.137, 0.129, 0.008), grille)
    add_tv_part(radio, "Display", Vector3(0.075, 0.034, 0.067),
        Vector3(0.111, 0.045, 0.007), display)

    # Several fine grille ribs combined in one static mesh.
    var ribs := SurfaceTool.new()
    ribs.begin(Mesh.PRIMITIVE_TRIANGLES)
    var rib := BoxMesh.new()
    rib.size = Vector3(0.121, 0.0025, 0.003)
    for index in range(9):
        ribs.append_from(rib, 0, Transform3D(Basis.IDENTITY,
            Vector3(-0.077, -0.048 + float(index) * 0.012, 0.072)))
    var speaker_detail := MeshInstance3D.new()
    speaker_detail.name = "SpeakerGrille"
    speaker_detail.mesh = ribs.commit()
    speaker_detail.material_override = plastic
    speaker_detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    radio.add_child(speaker_detail)

    # Tuning and volume dials share one mesh and one material.
    var dials := SurfaceTool.new()
    dials.begin(Mesh.PRIMITIVE_TRIANGLES)
    var knob := CylinderMesh.new()
    knob.top_radius = 0.019
    knob.bottom_radius = 0.019
    knob.height = 0.014
    knob.radial_segments = 16
    knob.rings = 1
    for offset in [0.039, 0.111]:
        dials.append_from(knob, 0, Transform3D(
            Basis(Vector3.RIGHT, PI * 0.5),
            Vector3(float(offset), -0.036, 0.074)
        ))
    var dial_visual := MeshInstance3D.new()
    dial_visual.name = "ControlDials"
    dial_visual.mesh = dials.commit()
    dial_visual.material_override = metal
    dial_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    radio.add_child(dial_visual)

    # Folded antenna, no animation or active electronics.
    add_tv_part(radio, "Antenna", Vector3(0.0, 0.091, -0.035),
        Vector3(0.25, 0.009, 0.009), metal)

    var shape := BoxShape3D.new()
    shape.size = Vector3(0.32, 0.17, 0.15)
    var collision := CollisionShape3D.new()
    collision.shape = shape
    radio.add_child(collision)

    var broadcast := preload(
        "res://scripts/audio/bedroom_radio_broadcast.gd"
    ).new()
    broadcast.name = "CityNewsBroadcast"
    radio.add_child(broadcast)

    print("[Residence] Bedroom radio placed.")


func create_table(
    origin: Vector3,
    width: float,
    depth: float
) -> void:
    box("TableTop",
        origin + Vector3(0, 0.85, 0),
        Vector3(width, 0.12, depth), WOOD)

    for x in [-1.0, 1.0]:
        for z in [-1.0, 1.0]:
            var leg := box("TableLeg",
                origin + Vector3(
                    x * (width / 2.0 - 0.1),
                    0.45,
                    z * (depth / 2.0 - 0.1)
                ),
                Vector3(0.08, 0.7, 0.08), METAL)
            leg.set_meta(
                "residence_static_group",
                "TableLegs_" + str(origin)
            )


func get_material(color: Color) -> StandardMaterial3D:
    if materials.has(color):
        return materials[color]

    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.85

    materials[color] = material

    return material


func box(
    object_name: String,
    location: Vector3,
    dimensions: Vector3,
    color: Color,
    collision: bool = true
) -> MeshInstance3D:
    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()

    mesh.size = dimensions
    visual.name = object_name
    visual.mesh = mesh
    visual.position = location
    if object_name in ["TableTop", "Shelf"]:
        visual.material_override = preload(
            "res://assets/materials/environment/furniture_wood.tres"
        )
    elif color == WALL:
        visual.material_override = preload(
            "res://assets/materials/environment/interior_wall.tres"
        )
    else:
        visual.material_override = get_material(color)

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual, true)

    if collision:
        var body := StaticBody3D.new()
        var collider := CollisionShape3D.new()
        var shape := BoxShape3D.new()

        shape.size = dimensions
        collider.shape = shape

        visual.add_child(body)
        body.add_child(collider)

    return visual


func create_entrance_door() -> void:
    var door := AnimatableBody3D.new()

    door.name = "EntranceDoor"

    door.set_script(
        preload(
            "res://scripts/interaction/interactive_door.gd"
        )
    )

    door.position = Vector3(-0.77, 0.1, 3.9)

    var panel := MeshInstance3D.new()
    var mesh := BoxMesh.new()

    mesh.size = Vector3(1.54, 2.16, 0.09)

    panel.mesh = mesh
    panel.position = Vector3(0.77, 1.08, 0)
    panel.material_override = preload(
        "res://assets/materials/environment/door_wood.tres"
    )

    panel.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    door.add_child(panel)

    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = mesh.size
    collider.shape = shape
    collider.position = panel.position

    door.add_child(collider)

    for side in [-1.0, 1.0]:
        var handle := MeshInstance3D.new()
        var handle_mesh := BoxMesh.new()

        handle_mesh.size = Vector3(0.18, 0.05, 0.08)

        handle.mesh = handle_mesh

        handle.position = Vector3(
            1.35,
            1.05,
            side * 0.08
        )

        handle.material_override = get_material(METAL)

        door.add_child(handle)

    add_child(door)

    print("[Residence] Interactive door created")


func create_electrical_system() -> void:
    var light_switch := AnimatableBody3D.new()

    light_switch.name = "LightSwitch"

    light_switch.set_script(
        preload(
            "res://scripts/interaction/light_switch.gd"
        )
    )

    light_switch.position = Vector3(
        1.3, 1.35, 3.76
    )

    var switch_visual := MeshInstance3D.new()
    var switch_mesh := BoxMesh.new()

    switch_mesh.size = Vector3(0.12, 0.18, 0.06)

    switch_visual.mesh = switch_mesh
    switch_visual.material_override = get_material(
        Color("#d8d8d5")
    )

    light_switch.add_child(switch_visual)

    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = switch_mesh.size
    collider.shape = shape

    light_switch.add_child(collider)

    var indicator := MeshInstance3D.new()
    var indicator_mesh := BoxMesh.new()

    indicator_mesh.size = Vector3(0.045, 0.075, 0.025)

    indicator.mesh = indicator_mesh
    indicator.position = Vector3(0, 0, -0.04)

    var indicator_material := StandardMaterial3D.new()
    indicator_material.albedo_color = Color("#454545")

    indicator.material_override = indicator_material

    light_switch.add_child(indicator)

    light_switch.set("indicator", indicator)
    light_switch.set(
        "indicator_material",
        indicator_material
    )

    var positions: Array[Vector3] = [
        Vector3(-2.8, 2.98, -1.8),
        Vector3(2.8, 2.98, -1.8),
        Vector3(0, 2.98, 1.8)
    ]

    var lights: Array[OmniLight3D] = []
    var lamp_materials: Array[StandardMaterial3D] = []

    for location in positions:
        box(
            "CeilingFixture",
            location,
            Vector3(0.65, 0.1, 0.35),
            FRAME,
            false
        )

        var diffuser := box(
            "LampDiffuser",
            location - Vector3(0, 0.065, 0),
            Vector3(0.58, 0.04, 0.28),
            Color("#929292"),
            false
        )

        var lamp_material := StandardMaterial3D.new()

        lamp_material.albedo_color = Color("#929292")
        lamp_material.emission = Color("#fff1cf")
        lamp_material.emission_energy_multiplier = 1.5

        diffuser.material_override = lamp_material

        var light := OmniLight3D.new()

        light.position = location - Vector3(0, 0.2, 0)
        light.light_color = Color("#fff1dc")
        light.light_energy = 1.5
        light.omni_range = 5.5
        light.omni_attenuation = 1.4
        light.shadow_enabled = false
        light.visible = false

        add_child(light)

        lights.append(light)
        lamp_materials.append(lamp_material)

    light_switch.set("lights", lights)
    light_switch.set("lamp_materials", lamp_materials)

    add_child(light_switch)

    print("[Electrical] Residence system initialized")


func batch_static_furniture() -> void:
    var groups: Dictionary = {}
    var saved: int = 0

    for child in get_children():
        if not child is MeshInstance3D:
            continue

        var visual := child as MeshInstance3D

        if not visual.has_meta("residence_static_group"):
            continue

        if visual.mesh == null or not visual.visible:
            continue

        if visual.get_script() != null:
            continue

        if visual.mesh.get_surface_count() != 1:
            continue

        if visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
            continue

        var material := visual.get_active_material(0) as StandardMaterial3D

        if material == null:
            continue

        if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
            continue

        if material.emission_enabled:
            continue

        if material.uv1_triplanar or material.uv2_triplanar:
            continue

        var group := str(visual.get_meta("residence_static_group"))

        if not groups.has(group):
            groups[group] = []

        groups[group].append(visual)

    for group in groups:
        var parts: Array = groups[group]

        if parts.size() < 2:
            continue

        var first := parts[0] as MeshInstance3D
        var material := first.get_active_material(0)
        var compatible := true

        for part in parts:
            var visual := part as MeshInstance3D

            if visual.get_active_material(0) != material:
                compatible = false
                break

            if visual.layers != first.layers:
                compatible = false
                break

        if not compatible:
            continue

        var tool := SurfaceTool.new()
        tool.begin(Mesh.PRIMITIVE_TRIANGLES)

        for part in parts:
            var visual := part as MeshInstance3D

            tool.append_from(
                visual.mesh,
                0,
                visual.transform
            )

        var mesh := tool.commit()

        if mesh == null:
            continue

        var merged := MeshInstance3D.new()
        merged.name = "ResidenceFurnitureBatch"
        merged.mesh = mesh
        merged.material_override = material
        merged.layers = first.layers

        merged.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        add_child(merged, true)

        var all_interior := true

        for part in parts:
            if not interior_visual_ids.has(part.get_instance_id()):
                all_interior = false
                break

        if all_interior:
            interior_visual_ids.append(merged.get_instance_id())


        for part in parts:
            var visual := part as MeshInstance3D
            visual.visible = false

        saved += parts.size() - 1

    print(
        "[ResidenceFurnitureBatch] Visuals saved: ",
        saved
    )


# Limit rendering distance without changing physics or interaction.
func apply_interior_render_ranges() -> void:
    var optimized := 0
    var surfaces := 0

    for identifier in interior_visual_ids:
        if not is_instance_id_valid(identifier):
            continue

        var visual := instance_from_id(identifier) as GeometryInstance3D

        if not is_instance_valid(visual):
            continue

        if not is_ancestor_of(visual):
            continue

        if not visual.is_visible_in_tree():
            continue

        if visual.visibility_range_end > 0.0:
            continue

        visual.visibility_range_end = INTERIOR_RENDER_DISTANCE
        visual.visibility_range_end_margin = INTERIOR_RENDER_MARGIN
        visual.visibility_range_fade_mode = (
            GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
        )

        optimized += 1

        if visual is MeshInstance3D and visual.mesh != null:
            surfaces += visual.mesh.get_surface_count()

    interior_visual_ids.clear()

    print(
        "[ResidenceInteriorCulling] Visuals: ", optimized,
        " | Surfaces: ", surfaces,
        " | Distance: ", INTERIOR_RENDER_DISTANCE
    )


func setup_residence_presence() -> void:
    if has_node("ResidencePresence"):
        return

    var world := get_parent()

    if not is_instance_valid(world):
        return

    var player := world.get_node_or_null("Player") as CollisionObject3D

    if not is_instance_valid(player):
        push_warning("[ResidencePresence] Player not found.")
        return

    var area := Area3D.new()
    area.name = "ResidencePresence"
    area.position = Vector3(0, 1.55, 0)
    area.collision_layer = 0
    area.collision_mask = player.collision_layer
    area.monitorable = false
    area.monitoring = true

    var shape := BoxShape3D.new()
    shape.size = Vector3(9.6, 2.9, 7.6)

    var collision := CollisionShape3D.new()
    collision.shape = shape
    area.add_child(collision)

    area.body_exited.connect(
        _on_residence_body_exited.bind(player)
    )

    add_child(area)

    print("[ResidencePresence] Appliance shutdown enabled.")


func _on_residence_body_exited(
    body: Node3D,
    player: CollisionObject3D
) -> void:
    if body != player:
        return

    var television := find_child("BedroomTV", true, false)

    if is_instance_valid(television):
        television.call("set_power", false)

    var radio := find_child("BedroomRadio", true, false)

    if is_instance_valid(radio):
        var broadcast := radio.get_node_or_null("CityNewsBroadcast")

        if is_instance_valid(broadcast):
            broadcast.call("set_radio_enabled", false)

    print("[ResidencePresence] Player exited. Appliances OFF.")
