extends Node3D

var atmosphere: Node
var displays: Array[Label3D] = []
var last_time := ""
var update_timer := 0.0


func _ready() -> void:
    var metal := StandardMaterial3D.new()
    metal.albedo_color = Color("#30353b")
    metal.metallic = 0.45
    metal.roughness = 0.65

    var screen := StandardMaterial3D.new()
    screen.albedo_color = Color("#080e12")
    screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

    create_box(
        Vector3(0, 1.5, 0),
        Vector3(0.45, 3.0, 0.45),
        metal, true
    )

    create_box(
        Vector3(0, 0.10, 0),
        Vector3(0.8, 0.20, 0.8),
        metal, true
    )

    create_box(
        Vector3(0, 3.4, 0),
        Vector3(1.8, 1.2, 0.32),
        metal, true
    )

    for side in [-1.0, 1.0]:
        create_box(
            Vector3(0, 3.4, side * 0.18),
            Vector3(1.66, 1.06, 0.04),
            screen
        )

        var title := Label3D.new()
        title.text = "HORÁRIO LOCAL"
        title.font_size = 48
        title.pixel_size = 0.002
        title.outline_size = 0
        title.modulate = Color("#92aaa5")

        add_child(title)
        title.position = Vector3(0, 3.75, side * 0.21)

        var display := Label3D.new()
        display.text = "--:--"
        display.font_size = 128
        display.pixel_size = 0.0035
        display.outline_size = 0
        display.modulate = Color("#c0ffe2")

        add_child(display)
        display.position = Vector3(0, 3.35, side * 0.21)

        if side < 0.0:
            title.rotation.y = PI
            display.rotation.y = PI

        displays.append(display)

    print("[PublicClock] Digital clock initialized.")


func _process(delta: float) -> void:
    update_timer += delta

    if update_timer < 0.25:
        return

    update_timer = 0.0

    if not is_instance_valid(atmosphere):
        return

    var world_time := str(
        atmosphere.call("get_world_time")
    ).substr(0, 5)

    if world_time == last_time:
        return

    last_time = world_time

    for display in displays:
        display.text = world_time


func create_box(
    position_value: Vector3,
    size_value: Vector3,
    material: StandardMaterial3D,
    collision: bool = false
) -> void:
    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()

    mesh.size = size_value
    mesh.material = material
    visual.mesh = mesh
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    add_child(visual)
    visual.position = position_value

    if collision:
        var body := StaticBody3D.new()
        var collider := CollisionShape3D.new()
        var shape := BoxShape3D.new()

        shape.size = size_value
        collider.shape = shape

        add_child(body)
        body.position = position_value
        body.add_child(collider)
