extends SceneTree

const ChunkStateStore = preload(
    "res://scripts/world/streaming/chunk_state_store.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)


func run_tests() -> void:
    var store := ChunkStateStore.new()

    var a := Vector2i(0, 0)
    var b := Vector2i(-2, 3)

    check(
        store.get_region_count() == 0,
        "Initial store empty"
    )

    check(
        not store.has_entity(a, &"door"),
        "Missing entity"
    )

    check(
        store.get_entity(a, &"door").is_empty(),
        "Missing entity returns empty state"
    )

    var state := {
        "opened": true,
        "locked": false,
        "position": Vector3(1.0, 2.0, 3.0),
        "inventory": ["key", "document"],
        "settings": {"enabled": true}
    }

    check(
        store.save_entity(a, &"door", state),
        "Entity state saved"
    )

    check(
        store.has_entity(a, &"door"),
        "Entity registered"
    )

    check(
        store.get_entity(a, &"door") == state,
        "State preserved"
    )

    state["opened"] = false
    state["inventory"].clear()
    state["settings"]["enabled"] = false

    var restored := store.get_entity(a, &"door")

    check(restored["opened"], "Input isolated")

    check(
        restored["inventory"].size() == 2,
        "Nested array isolated"
    )

    check(
        restored["settings"]["enabled"],
        "Nested dictionary isolated"
    )

    restored["opened"] = false
    restored["inventory"].clear()
    restored["settings"]["enabled"] = false

    check(
        store.get_entity(a, &"door")["opened"],
        "Output isolated"
    )

    check(
        store.get_entity(a, &"door")["inventory"].size() == 2,
        "Output array isolated"
    )

    check(
        store.get_entity(a, &"door")["settings"]["enabled"],
        "Output dictionary isolated"
    )

    check(
        store.save_entity(
            b, &"door", {"opened": false}
        ),
        "Same identifier in different region"
    )

    check(
        not store.get_entity(b, &"door")["opened"],
        "Independent regional state"
    )

    check(
        store.get_entity(a, &"door")["opened"],
        "Original region preserved"
    )

    check(
        store.save_entity(
            a, &"camera", {"enabled": false}
        ),
        "Multiple entities per region"
    )

    check(
        store.get_entity_count(a) == 2,
        "Regional entity count"
    )

    check(
        store.get_region_count() == 2,
        "Region count"
    )

    var region := store.get_region(a)
    region[&"door"]["opened"] = false
    region.erase(&"camera")

    check(
        store.get_entity(a, &"door")["opened"],
        "Region snapshot isolated"
    )

    check(
        store.has_entity(a, &"camera"),
        "Region snapshot cannot remove entities"
    )

    check(
        not store.save_entity(a, &"", {}),
        "Empty identifier rejected"
    )

    check(
        not store.save_entity(a, &"   ", {}),
        "Whitespace identifier rejected"
    )

    var node := Node3D.new()

    check(
        not store.save_entity(
            a, &"invalid", {"node": node}
        ),
        "Physical node references rejected"
    )

    check(
        not store.save_entity(
            a, &"invalid", {"nested": [node]}
        ),
        "Nested node references rejected"
    )

    node.free()

    check(
        not store.save_entity(
            a, &"invalid", {"value": INF}
        ),
        "Infinite value rejected"
    )

    check(
        not store.save_entity(
            a, &"invalid", {"value": NAN}
        ),
        "NaN rejected"
    )

    check(
        not store.save_entity(
            a, &"invalid", {"position": Vector3(INF, 0, 0)}
        ),
        "Invalid vector rejected"
    )

    check(
        not store.save_entity(
            a, &"invalid", {"resource": Resource.new()}
        ),
        "Resource references rejected"
    )

    check(
        not store.save_entity(
            a, &"door", {"invalid": INF}
        ),
        "Invalid replacement rejected"
    )

    check(
        store.get_entity(a, &"door")["opened"],
        "Failed replacement preserves previous state"
    )

    var nested: Variant = 0

    for index in range(40):
        nested = [nested]

    check(
        not store.save_entity(
            a, &"invalid", {"nested": nested}
        ),
        "Excessive nesting rejected"
    )

    check(
        store.save_entity(
            a, &"door", {"opened": false}
        ),
        "Valid replacement accepted"
    )

    check(
        not store.get_entity(a, &"door")["opened"],
        "Replacement restored correctly"
    )

    check(
        store.save_entity(a, &"empty", {}),
        "Empty state accepted"
    )

    check(
        store.has_entity(a, &"empty"),
        "Empty state distinguishable from missing entity"
    )

    check(
        store.erase_entity(a, &"empty"),
        "Empty state removed"
    )

    check(
        store.erase_entity(a, &"camera"),
        "Entity removed"
    )

    check(
        not store.erase_entity(a, &"camera"),
        "Repeated removal rejected"
    )

    check(
        store.erase_entity(a, &"door"),
        "Last regional entity removed"
    )

    check(
        store.get_region_count() == 1,
        "Empty region automatically removed"
    )

    check(
        store.has_entity(b, &"door"),
        "Other region preserved"
    )

    check(
        store.erase_region(b),
        "Entire region removed"
    )

    check(
        store.get_region_count() == 0,
        "All regions removed"
    )

    store.save_entity(a, &"door", {"opened": true})
    store.save_entity(b, &"camera", {"enabled": false})

    store.clear()

    check(
        store.get_region_count() == 0,
        "Session state cleared"
    )

    print(
        "[ChunkStateStore] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)
