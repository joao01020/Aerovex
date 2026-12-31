extends Node

const CaptureOperation = preload(
    "res://scripts/hacking/capture_operation.gd"
)

const DroneStorage = preload(
    "res://scripts/storage/drone_storage.gd"
)

const CorporateNetwork = preload(
    "res://scripts/network/corporate_network.gd"
)

const Building = preload(
    "res://scripts/environment/buildings/reconnaissance_building.gd"
)

signal capture_completed(filename: String)
signal monitoring_started

const MINIMUM_SIGNAL: float = 0.4

@onready var drone = $"../Drone"
@onready var network_service = $"../NetworkService"
@onready var sleep_service = $"../SleepService"
var building: Node3D

const ResidentialInvestigation = preload("res://scripts/investigations/residential_investigation.gd")
var residential: Node

var operation := CaptureOperation.new()
var storage := DroneStorage.new()

var capture_sequence: int = 0


func _ready() -> void:
    var startup_city := get_node_or_null("../City")
    if startup_city != null and startup_city.has_method("wait_for_startup_generation"):
        await startup_city.call("wait_for_startup_generation")
    building = $"../City/ReconnaissanceBuilding"
    sleep_service.night_cycle.night_changed.connect(
        on_night_changed
    )

    operation.credential_captured.connect(
        on_credential_captured
    )

    residential = ResidentialInvestigation.new()
    residential.name = "ResidentialInvestigation"
    residential.configure(drone, network_service, storage, get_node("../Player"), get_node("../PlayerInventory"))
    add_child(residential)

    print("[Hacking] Service initialized.")


func is_on_rooftop() -> bool:
    var position := building.to_local(
        drone.global_position
    )

    return (
        absf(position.x) <= Building.WIDTH / 2.0 - 1.0
        and absf(position.z) <= Building.DEPTH / 2.0 - 1.0
        and position.y >= Building.HEIGHT
        and position.y <= Building.HEIGHT + 0.9
    )


func get_available_networks() -> Array[Dictionary]:
    return network_service.scan_networks(
        drone.global_position
    )


func get_network(network_id: String) -> Dictionary:
    for network in get_available_networks():
        if network["id"] == network_id:
            return network

    return {}


func get_conditions(network_id: String) -> Dictionary:
    var network := get_network(network_id)

    var signal_strength: float = float(
        network.get("signal", 0.0)
    )

    var deployed: bool = not drone.is_stored()

    var stationary: bool = drone.can_be_collected()

    var rooftop := is_on_rooftop()

    var network_valid := (
        not network.is_empty()
        and network_id == CorporateNetwork.ROUTER_ID
    )

    return {
        "deployed": deployed,
        "stationary": stationary,
        "rooftop": rooftop,
        "network_valid": network_valid,
        "signal": signal_strength,
        "valid": (
            deployed
            and stationary
            and rooftop
            and network_valid
            and signal_strength >= MINIMUM_SIGNAL
        )
    }


func start_monitoring(network_id: String) -> bool:
    var conditions := get_conditions(network_id)

    if not conditions["valid"]:
        return false

    if operation.state == CaptureOperation.State.INTERRUPTED:
        operation.reset()

    if operation.state != CaptureOperation.State.IDLE:
        return false

    var network := get_network(network_id)

    capture_sequence += 1

    var started: bool = operation.start(
        network_id,
        str(network["network_name"]),
        "capture_%04d" % capture_sequence,
        sleep_service.get_current_night(),
        true
    )

    if started:
        monitoring_started.emit()

    return started


func cancel_monitoring() -> bool:
    return operation.interrupt("cancelled")


func _physics_process(_delta: float) -> void:
    if not operation.is_monitoring():
        return

    var information := operation.get_information()

    var conditions := get_conditions(
        information["network_id"]
    )

    operation.update_conditions(
        conditions["valid"]
    )


func on_night_changed(
    _previous_night: int,
    current_night: int
) -> void:
    if not operation.is_monitoring():
        return

    var information := operation.get_information()

    var conditions := get_conditions(
        information["network_id"]
    )

    operation.on_night_advanced(
        current_night,
        conditions["valid"],
        storage
    )


func on_credential_captured(filename: String) -> void:
    print("[Hacking] Virtual credential captured: ", filename)

    capture_completed.emit(filename)
