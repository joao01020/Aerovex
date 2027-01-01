extends StaticBody3D

var drone: RigidBody3D
var telemetry: Node
var inventory: Node

var led_material := StandardMaterial3D.new()
var last_led_state := -1

const OFF := Color("#343c43")
const RED := Color("#e36b61")
const AMBER := Color("#dfb45e")
const GREEN := Color("#72c9a7")


func _ready() -> void:
    var shell := StandardMaterial3D.new()
    shell.albedo_color = Color("#20272e")
    shell.roughness = 0.85

    var rubber := StandardMaterial3D.new()
    rubber.albedo_color = Color("#101519")
    rubber.roughness = 1.0

    var metal := StandardMaterial3D.new()
    metal.albedo_color = Color("#b8a77a")
    metal.metallic = 0.65
    metal.roughness = 0.45

    add_piece(
        Vector3(0, 0.03, 0),
        Vector3(0.45, 0.06, 0.32),
        shell
    )

    add_piece(
        Vector3(0, 0.065, 0),
        Vector3(0.40, 0.01, 0.27),
        rubber
    )

    for index in range(4):
        add_piece(
            Vector3(
                -0.06 + index * 0.04,
                0.074,
                0.0
            ),
            Vector3(0.018, 0.008, 0.055),
            metal
        )

    led_material.albedo_color = OFF
    led_material.emission_enabled = true
    led_material.emission = OFF

    add_piece(
        Vector3(0.13, 0.035, 0.161),
        Vector3(0.055, 0.009, 0.004),
        led_material
    )

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = Vector3(0.45, 0.075, 0.32)

    collision.shape = shape
    collision.position.y = 0.0375

    add_child(collision)

    call_deferred("bind_services")

    print("[DroneCharging] DC-01 station created")


func add_piece(
    center: Vector3,
    dimensions: Vector3,
    material: Material
) -> void:
    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()

    mesh.size = dimensions
    visual.mesh = mesh
    visual.position = center
    visual.material_override = material

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(visual)


func bind_services() -> void:
    var world := get_tree().current_scene

    if world == null:
        return

    drone = world.get_node_or_null(
        "Drone"
    ) as RigidBody3D

    telemetry = world.get_node_or_null(
        "Telemetry"
    )

    inventory = world.get_node_or_null(
        "PlayerInventory"
    )

    var timer := Timer.new()
    timer.wait_time = 1.0
    timer.timeout.connect(update_led)

    add_child(timer)
    timer.start()

    update_led()


func can_interact() -> bool:
    return (
        is_instance_valid(drone)
        and is_instance_valid(telemetry)
        and is_instance_valid(inventory)
        and bool(telemetry.get("drone_status_enabled"))
    )


func get_interaction_prompt() -> String:
    if is_instance_valid(drone):
        if bool(drone.get("repair_in_progress")):
            return "Drone em manutenção"

    if not can_interact():
        return ""

    var percentage := float(
        telemetry.call("get_charging_percentage")
    )

    if bool(drone.get("charging_connected")):
        if percentage >= 100.0:
            return "[E] Retirar drone - Carga completa"

        return "[E] Desconectar drone - Carregando %d%%" % int(
            percentage
        )

    if not bool(inventory.call("has_drone")):
        return "Recolha o drone para carregar"

    return "[E] Conectar drone - Bateria %d%%" % int(
        percentage
    )


func interact() -> void:
    if is_instance_valid(drone):
        if bool(drone.get("repair_in_progress")):
            return

    if not can_interact():
        return

    if bool(drone.get("charging_connected")):
        drone.set("charging_connected", false)

        print("[DroneCharging] Drone disconnected")

    elif (
        bool(inventory.call("has_drone"))
        and bool(drone.get("stored"))
    ):
        drone.set("charging_connected", true)

        print("[DroneCharging] Drone connected")

    update_led()


func update_led() -> void:
    if not can_interact():
        return

    var state := 0

    if bool(drone.get("charging_connected")):
        var percentage := float(
            telemetry.call("get_charging_percentage")
        )

        if percentage >= 100.0:
            state = 3
        elif percentage <= 15.0:
            state = 1
        else:
            state = 2

    if state == last_led_state:
        return

    last_led_state = state

    var color: Color = [
        OFF, RED, AMBER, GREEN
    ][state]

    led_material.albedo_color = color
    led_material.emission = color
    led_material.emission_energy_multiplier = (
        0.0 if state == 0 else 0.8
    )
