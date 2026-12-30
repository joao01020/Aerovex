extends Node

const NetworkRegistry = preload(
    "res://scripts/network/network_registry.gd"
)

const CorporateNetwork = preload(
    "res://scripts/network/corporate_network.gd"
)

var registry := NetworkRegistry.new()
var initialized: bool = false


func _ready() -> void:
    var startup_city := get_node_or_null("../City")
    if startup_city != null and startup_city.has_method("wait_for_startup_generation"):
        await startup_city.call("wait_for_startup_generation")
    initialize()


func initialize() -> bool:
    if initialized:
        return true

    var building := get_node_or_null(
        "../City/ReconnaissanceBuilding"
    ) as Node3D

    if building == null:
        push_error("[Network] Corporate building not found.")
        return false

    if not CorporateNetwork.install(
        registry,
        building.global_transform
    ):
        push_error("[Network] Installation failed.")
        return false

    initialized = true

    print("[Network] Corporate infrastructure initialized.")
    print("[Network] Registered devices: ", registry.get_device_count())

    return true


func get_registry() -> NetworkRegistry:
    return registry


func scan_networks(
    observer_position: Vector3
) -> Array[Dictionary]:
    var results: Array[Dictionary] = []

    if not initialized:
        return results

    results = registry.scan_networks(observer_position)

    for result in results:
        if result["id"] == CorporateNetwork.ROUTER_ID:
            result["accessible"] = CorporateNetwork.can_access(
                registry,
                observer_position
            )

    return results
