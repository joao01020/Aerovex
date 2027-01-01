extends RefCounted
## Persistent inventory contents, independent of the physical drone.
## World ownership and pickup visibility are reconciled by their own systems.

const Inventory = preload("res://scripts/inventory/player_inventory.gd")

var inventory: Inventory


func _init(inventory_node: Inventory) -> void:
    inventory = inventory_node


func can_capture() -> bool:
    return is_instance_valid(inventory)


func export_save_state() -> Dictionary:
    if not can_capture():
        return {}

    return {
        "mission_items": inventory.get_mission_items(),
        "equipment": inventory.get_equipment()
    }


func validate_save_state(data: Dictionary) -> bool:
    return (
        data.size() == 2
        and validate_item_ids(data.get("mission_items"))
        and validate_item_ids(data.get("equipment"))
    )


func validate_item_ids(value: Variant) -> bool:
    if not value is Array:
        return false

    var seen: Dictionary = {}

    for item_id in value:
        if not item_id is String:
            return false

        if item_id.strip_edges().is_empty() or seen.has(item_id):
            return false

        seen[item_id] = true

    return true


func restore_save_state(data: Dictionary) -> bool:
    if not can_capture() or not validate_save_state(data):
        return false

    # Prepare both sets before applying either. Each array retains the
    # inventory's original ordering and exact, case-sensitive item IDs.
    var mission_items: Dictionary = {}
    var equipment: Dictionary = {}

    for item_id in data["mission_items"]:
        mission_items[item_id] = true

    for item_id in data["equipment"]:
        equipment[item_id] = true

    # Do not call store/remove methods: those emit collection events.
    # The runtime loader will refresh UI only after all systems succeed.
    # Leave stored_drone, drone_selected and inventory_open untouched.
    inventory._mission_items.clear()
    inventory._mission_items.merge(mission_items)
    inventory._equipment.clear()
    inventory._equipment.merge(equipment)

    return true
