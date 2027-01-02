extends StaticBody3D

const AerovexFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

const SAVE_PATH := "user://drone_maintenance.cfg"

const FULL_DURATION := 30.0
const EMERGENCY_DURATION := 300.0
const FIRST_FREE_DURATION := 120.0
const COST_PER_POINT := 250.0
const EMERGENCY_INTEGRITY := 40.0

var drone: RigidBody3D
var inventory: Node
var finance: Node

var repair_timer: Timer

var first_repair_used := false
var target_integrity := 100.0
var completed := false

var economy_enabled := (
    AerovexFeatures.enabled("drone-repair-economy")
)

var pending_quote: Dictionary = {}
var confirmation_until: int = 0
var transaction_sequence: int = 0
var starting := false

# Active order is captured with the aircraft; no independent timer save.
var active_order: Dictionary = {}
var persistence_managed := false

var maintenance_hud: CanvasLayer

var maintenance_notifications_enabled := (
    AerovexFeatures.enabled("drone-maintenance-notifications")
)

var maintenance_panel: CanvasLayer

var maintenance_ui_enabled := (
    AerovexFeatures.enabled("drone-maintenance-ui")
)



func _ready() -> void:
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = Vector3(0.32, 0.15, 0.30)

    collision.shape = shape
    collision.position.y = 0.075

    add_child(collision)

    repair_timer = Timer.new()
    repair_timer.one_shot = true
    repair_timer.timeout.connect(complete_repair)

    add_child(repair_timer)

    load_preferences()

    call_deferred("bind_services")

    print("[DroneRepair] Station initialized")


func bind_services() -> void:
    var world := get_tree().current_scene

    if world == null:
        return

    drone = world.get_node_or_null(
        "Drone"
    ) as RigidBody3D

    inventory = world.get_node_or_null(
        "PlayerInventory"
    )

    finance = world.get_node_or_null(
        "FinanceService"
    )


func load_preferences() -> void:
    var config := ConfigFile.new()

    if config.load(SAVE_PATH) == OK:
        first_repair_used = bool(
            config.get_value(
                "maintenance",
                "first_repair_used",
                false
            )
        )


func save_preferences() -> bool:
    var config := ConfigFile.new()

    config.set_value(
        "maintenance",
        "first_repair_used",
        first_repair_used
    )

    return config.save(SAVE_PATH) == OK


func can_interact() -> bool:
    return (
        is_instance_valid(drone)
        and is_instance_valid(inventory)
        and (
            not economy_enabled
            or is_instance_valid(finance)
        )
    )


func owns_drone() -> bool:
    return (
        can_interact()
        and inventory.get("stored_drone") == drone
        and bool(drone.get("stored"))
    )


func get_integrity() -> float:
    return clampf(
        float(drone.call("get_integrity")),
        0.0, 100.0
    )


func get_full_cost() -> int:
    if not economy_enabled or not first_repair_used:
        return 0

    return clampi(
        int(ceil(
            (100.0 - get_integrity())
            * COST_PER_POINT
        )),
        0, 25000
    )


func create_quote() -> Dictionary:
    var integrity := get_integrity()
    var cost := get_full_cost()

    if integrity >= 100.0:
        return {}

    var balance: int = 0

    if economy_enabled:
        balance = int(
            finance.call("get_bank_balance")
        )

    if cost == 0 or balance >= cost:
        return {
            "type": "full",
            "cost": cost,
            "duration": FULL_DURATION,
            "target": 100.0,
            "first_free": (
                economy_enabled
                and not first_repair_used
            )
        }

    if integrity < EMERGENCY_INTEGRITY:
        return {
            "type": "emergency",
            "cost": 0,
            "duration": EMERGENCY_DURATION,
            "target": EMERGENCY_INTEGRITY,
            "first_free": false
        }

    return {}


func get_interaction_prompt() -> String:
    if maintenance_ui_enabled and can_interact():
        return "[E] Manutenção do drone"

    if not can_interact():
        return ""

    if not repair_timer.is_stopped():
        return "Manutenção em andamento - %d s" % int(
            ceil(repair_timer.time_left)
        )

    if not owns_drone():
        return "Recolha o drone para iniciar a manutenção"

    if bool(drone.get("charging_connected")):
        return "Desconecte o drone do carregador"

    if get_integrity() >= 100.0:
        if completed:
            return "Manutenção concluída - Integridade 100%"

        return "Drone em perfeito estado"

    var quote := create_quote()

    if quote.is_empty():
        return "Saldo insuficiente - Reparo: %s" % str(
            finance.call("format_brl", get_full_cost())
        )

    var confirmed := (
        Time.get_ticks_msec() <= confirmation_until
        and pending_quote == quote
    )

    var prefix := "[E] Confirmar" if confirmed else "[E]"

    if quote["type"] == "emergency":
        return prefix + " reparo emergencial - Gratuito (40%)"

    if bool(quote["first_free"]):
        return prefix + " primeira manutenção gratuita"

    if int(quote["cost"]) == 0:
        return prefix + " manutenção gratuita"

    return prefix + " manutenção - " + str(
        finance.call("format_brl", int(quote["cost"]))
    )


func interact() -> void:
    if maintenance_ui_enabled:
        if can_interact():
            open_maintenance_panel()
        return

    if starting or not owns_drone():
        return

    if not repair_timer.is_stopped():
        return

    if not bool(drone.call("can_start_maintenance")):
        return

    var quote := create_quote()

    if quote.is_empty():
        return

    var now := Time.get_ticks_msec()

    # Require a second explicit interaction.
    if pending_quote != quote or now > confirmation_until:
        pending_quote = quote.duplicate(true)
        confirmation_until = now + 8000
        return

    starting = true

    start_repair(quote)

    pending_quote.clear()
    confirmation_until = 0
    starting = false


func start_repair(quote: Dictionary) -> void:
    if not bool(drone.call("begin_maintenance")):
        return

    var cost: int = int(quote["cost"])
    var payment_id := ""

    if cost > 0:
        var bank = finance.call("get_bank_wallet")

        if bank.is_batch_active():
            drone.set("repair_in_progress", false)
            return

        transaction_sequence += 1

        var transaction_id := "drone_repair:%d:%d:%d" % [
            int(Time.get_unix_time_from_system()),
            Time.get_ticks_usec(),
            transaction_sequence
        ]

        if not bool(bank.withdraw(
            transaction_id,
            cost,
            "Manutenção do drone"
        )):
            drone.set("repair_in_progress", false)
            return

        payment_id = transaction_id

        print(
            "[DroneRepair] Payment: ",
            finance.call("format_brl", cost)
        )

    if bool(quote["first_free"]):
        first_repair_used = true

        if not persistence_managed and not save_preferences():
            first_repair_used = false
            drone.set("repair_in_progress", false)

            push_warning(
                "[DroneRepair] Preference save failed"
            )
            return

    target_integrity = float(quote["target"])
    completed = false

    var duration: float = float(quote["duration"])

    if bool(quote["first_free"]):
        duration = FIRST_FREE_DURATION

    active_order = {
        "type": str(quote["type"]),
        "cost": cost,
        "payment_id": payment_id,
        "duration": duration,
        "target": target_integrity,
        "first_free": bool(quote["first_free"])
    }
    repair_timer.start(duration)

    if maintenance_notifications_enabled:
        show_maintenance_progress()

    print(
        "[DroneRepair] Started: ",
        quote["type"],
        " | Target: ",
        target_integrity
    )


func complete_repair() -> void:
    active_order.clear()
    if not is_instance_valid(drone):
        return

    if not owns_drone():
        drone.set("repair_in_progress", false)
        return

    completed = bool(
        drone.call(
            "finish_maintenance",
            target_integrity
        )
    )

    if completed:
        inventory.emit_signal("inventory_changed")

        print(
            "[DroneRepair] Completed: ",
            target_integrity
        )


func _exit_tree() -> void:
    if is_instance_valid(drone):
        if is_instance_valid(repair_timer):
            if not repair_timer.is_stopped():
                drone.set("repair_in_progress", false)


func open_maintenance_panel() -> void:
    if not is_instance_valid(maintenance_panel):
        maintenance_panel = preload(
            "res://scripts/ui/drone_maintenance_panel.gd"
        ).new()

        add_child(maintenance_panel)

    maintenance_panel.call("open_panel", self)


func request_panel_repair(emergency: bool) -> void:
    if starting or not owns_drone():
        return

    if not repair_timer.is_stopped():
        return

    if not bool(drone.call("can_start_maintenance")):
        return

    var quote: Dictionary

    if emergency:
        if not economy_enabled:
            return

        if get_integrity() >= EMERGENCY_INTEGRITY:
            return

        quote = {
            "type": "emergency",
            "cost": 0,
            "duration": EMERGENCY_DURATION,
            "target": EMERGENCY_INTEGRITY,
            "first_free": false
        }

    else:
        var cost := get_full_cost()

        if economy_enabled:
            if int(finance.call("get_bank_balance")) < cost:
                return

        quote = {
            "type": "full",
            "cost": cost,
            "duration": FULL_DURATION,
            "target": 100.0,
            "first_free": (
                economy_enabled and not first_repair_used
            )
        }

    starting = true
    start_repair(quote)
    starting = false


func show_maintenance_progress() -> void:
    if not is_instance_valid(maintenance_hud):
        maintenance_hud = preload(
            "res://scripts/ui/drone_maintenance_hud.gd"
        ).new()

        maintenance_hud.name = "DroneMaintenanceHUD"

        get_tree().current_scene.add_child(
            maintenance_hud
        )

    maintenance_hud.call("track_repair", self)
