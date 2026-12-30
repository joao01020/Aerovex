extends SceneTree

const ChunkCatalog = preload(
    "res://scripts/world/streaming/chunk_catalog.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    var catalog := ChunkCatalog.new()

    var first := create_scene()
    var second := create_scene()

    if first == null or second == null:
        check(false, "Test scenes created")
        finish()
        return

    var a := Vector2i(2, -3)
    var b := Vector2i(-4, 5)
    var c := Vector2i.ZERO
    var missing := Vector2i(99, 99)

    check(
        catalog.get_scene_count() == 0,
        "Catalog initially empty"
    )

    check(
        catalog.get_coordinates().is_empty(),
        "Initial coordinate list empty"
    )

    check(
        not catalog.has_scene(missing),
        "Unknown coordinate unavailable"
    )

    check(
        catalog.get_scene(missing) == null,
        "Unknown coordinate returns null"
    )

    check(
        not catalog.unregister_scene(missing),
        "Unknown coordinate removal rejected"
    )

    check(
        not catalog.register_scene(a, null),
        "Null scene rejected"
    )

    check(
        not catalog.register_scene(a, PackedScene.new()),
        "Empty packed scene rejected"
    )

    check(
        catalog.get_scene_count() == 0,
        "Invalid scenes do not modify catalog"
    )

    check(
        catalog.register_scene(a, first),
        "First scene registered"
    )

    check(
        catalog.has_scene(a),
        "First coordinate available"
    )

    check(
        catalog.get_scene(a) == first,
        "First scene identity preserved"
    )

    check(
        not catalog.register_scene(a, first),
        "Duplicate registration rejected"
    )

    check(
        not catalog.register_scene(a, second),
        "Implicit scene replacement rejected"
    )

    check(
        catalog.get_scene(a) == first,
        "Original scene remains registered"
    )

    check(
        catalog.register_scene(b, second),
        "Independent scene registered"
    )

    check(
        catalog.register_scene(c, first),
        "Scene resource can be shared"
    )

    check(
        catalog.get_scene_count() == 3,
        "Three coordinates registered"
    )

    var coordinates := catalog.get_coordinates()

    check(
        coordinates.size() == 3,
        "Coordinate list contains three entries"
    )

    check(
        coordinates.has(a),
        "First coordinate listed"
    )

    check(
        coordinates.has(b),
        "Second coordinate listed"
    )

    check(
        coordinates.has(c),
        "Origin coordinate listed"
    )

    coordinates.clear()

    check(
        catalog.get_coordinates().size() == 3,
        "Returned list cannot modify catalog"
    )

    check(
        catalog.unregister_scene(a),
        "First scene association removed"
    )

    check(
        not catalog.has_scene(a),
        "Removed coordinate unavailable"
    )

    check(
        catalog.get_scene(a) == null,
        "Removed coordinate returns null"
    )

    check(
        catalog.get_scene(c) == first,
        "Shared scene association preserved"
    )

    check(
        catalog.get_scene(b) == second,
        "Independent association preserved"
    )

    check(
        catalog.get_scene_count() == 2,
        "Catalog count updated after removal"
    )

    check(
        catalog.register_scene(a, second),
        "Removed coordinate can be registered again"
    )

    check(
        catalog.get_scene(a) == second,
        "New scene association preserved"
    )

    check(
        catalog.unregister_scene(a),
        "First coordinate removed again"
    )

    check(
        catalog.unregister_scene(b),
        "Second coordinate removed"
    )

    check(
        catalog.unregister_scene(c),
        "Origin coordinate removed"
    )

    check(
        catalog.get_scene_count() == 0,
        "Catalog returns to empty state"
    )

    check(
        catalog.get_coordinates().is_empty(),
        "Final coordinate list empty"
    )

    finish()


func create_scene() -> PackedScene:
    var node := Node3D.new()
    var scene := PackedScene.new()
    var result := scene.pack(node)

    node.free()

    if result != OK:
        return null

    return scene


func finish() -> void:
    print(
        "[ChunkCatalog] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
