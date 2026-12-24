extends SceneTree

const Inventory = preload(
    "res://scripts/inventory/player_inventory.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    var inventory := Inventory.new()

    check(
        inventory.get_mission_items().is_empty(),
        "Initial mission inventory is empty"
    )

    check(
        inventory.store_mission_item("mission_02_usb"),
        "USB drive stored"
    )

    check(
        inventory.has_mission_item("mission_02_usb"),
        "USB drive available"
    )

    check(
        not inventory.store_mission_item("mission_02_usb"),
        "Duplicate item rejected"
    )

    check(
        not inventory.store_mission_item(""),
        "Empty item rejected"
    )

    check(
        not inventory.store_mission_item("   "),
        "Blank item rejected"
    )

    check(
        inventory.get_mission_items().size() == 1,
        "Inventory contains one item"
    )

    check(
        not inventory.has_drone(),
        "Drone inventory remains independent"
    )

    var items := inventory.get_mission_items()
    items.clear()

    check(
        inventory.has_mission_item("mission_02_usb"),
        "Inventory protected from external modification"
    )

    check(
        inventory.remove_mission_item("mission_02_usb"),
        "USB drive removed"
    )

    check(
        not inventory.has_mission_item("mission_02_usb"),
        "Removed item unavailable"
    )

    check(
        not inventory.remove_mission_item("mission_02_usb"),
        "Duplicate removal rejected"
    )

    inventory.free()

    print("")
    print("===== MISSION INVENTORY TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        printerr("[FAIL] ", description)
