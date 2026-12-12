extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

const ChunkRecord = preload(
    "res://scripts/world/streaming/chunk_record.gd"
)

const ChunkLoader = preload(
    "res://scripts/world/streaming/chunk_loader.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var config := ChunkConfig.new()
    var loader := ChunkLoader.new()
    var parent := Node3D.new()

    root.add_child(parent)

    var scene := create_test_scene()
    var invalid_scene := create_invalid_scene()
    var empty_scene := PackedScene.new()

    var coordinate := Vector2i(2, -3)
    var record := ChunkRecord.new(coordinate)

    check(scene.can_instantiate(), "Valid test scene")
    check(loader.get_instance_count() == 0, "Empty loader")

    check(
        not loader.has_instance(coordinate),
        "Missing instance"
    )

    check(
        loader.get_instance(coordinate) == null,
        "Missing instance lookup"
    )

    check(
        not loader.load_chunk(null, scene, config),
        "Null record rejected"
    )

    check(
        not loader.load_chunk(record, null, config),
        "Null scene rejected"
    )

    check(
        not loader.load_chunk(record, scene, null),
        "Null configuration rejected"
    )

    check(
        not loader.load_chunk(record, empty_scene, config),
        "Empty scene rejected"
    )

    config.chunk_size = 0.0

    check(
        not loader.load_chunk(record, scene, config),
        "Invalid configuration rejected"
    )

    config.chunk_size = 36.0

    check(
        not loader.activate_chunk(record, parent),
        "Unloaded chunk cannot activate"
    )

    check(
        not loader.load_chunk(record, invalid_scene, config),
        "Non-3D scene rejected"
    )

    check(
        record.get_state() == ChunkState.State.UNLOADED,
        "Failed loading restores state"
    )

    check(
        loader.get_instance_count() == 0,
        "Failed loading leaves no instance"
    )

    check(
        loader.load_chunk(record, scene, config),
        "Load valid chunk"
    )

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Loaded state"
    )

    check(
        loader.has_instance(coordinate),
        "Loaded instance registered"
    )

    check(
        loader.get_instance_count() == 1,
        "One loaded instance"
    )

    var instance := loader.get_instance(coordinate)

    if instance == null:
        check(false, "Loaded instance exists")
        parent.free()
        finish()
        return

    check(
        instance.position.is_equal_approx(
            Vector3(72, 0, -108)
        ),
        "Correct chunk position"
    )

    check(
        instance.name == "Chunk_2_-3",
        "Correct instance name"
    )

    check(
        instance.get_meta("chunk_coordinate") == coordinate,
        "Coordinate metadata preserved"
    )

    check(
        instance.get_node_or_null("Geometry") != null,
        "Scene children preserved"
    )

    check(
        instance.get_node_or_null("Collision") != null,
        "Collision body preserved"
    )

    check(
        instance.get_node_or_null("Collision/Shape") != null,
        "Collision shape preserved"
    )

    check(
        instance.get_parent() == null,
        "Loaded instance has no parent"
    )

    check(
        not instance.is_inside_tree(),
        "Loaded instance remains outside tree"
    )

    check(
        not loader.load_chunk(record, scene, config),
        "Duplicate loading rejected"
    )

    check(
        not loader.activate_chunk(record, null),
        "Null activation parent rejected"
    )

    var detached_parent := Node3D.new()

    check(
        not loader.activate_chunk(record, detached_parent),
        "Detached parent rejected"
    )

    detached_parent.free()

    check(
        record.get_state() == ChunkState.State.LOADED,
        "Failed activation preserves loaded state"
    )

    check(
        loader.activate_chunk(record, parent),
        "Activate loaded chunk"
    )

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Active state"
    )

    check(
        instance.get_parent() == parent,
        "Correct activation parent"
    )

    check(
        instance.is_inside_tree(),
        "Active instance enters tree"
    )

    check(
        parent.get_child_count() == 1,
        "One active chunk"
    )

    check(
        not loader.activate_chunk(record, parent),
        "Duplicate activation rejected"
    )

    var second_coordinate := Vector2i(-4, 5)
    var second := ChunkRecord.new(second_coordinate)

    check(
        loader.load_chunk(second, scene, config),
        "Load independent chunk"
    )

    check(
        loader.get_instance_count() == 2,
        "Two independent instances"
    )

    check(
        loader.activate_chunk(second, parent),
        "Activate independent chunk"
    )

    var second_instance := loader.get_instance(second_coordinate)

    check(
        second_instance != null and second_instance != instance,
        "Distinct scene instances"
    )

    check(
        second_instance != null
        and second_instance.position.is_equal_approx(
            Vector3(-144, 0, 180)
        ),
        "Independent chunk position"
    )

    check(
        parent.get_child_count() == 2,
        "Two active chunks"
    )

    var duplicate := ChunkRecord.new(coordinate)

    check(
        not loader.load_chunk(duplicate, scene, config),
        "Duplicate coordinate rejected"
    )

    check(
        duplicate.get_state() == ChunkState.State.UNLOADED,
        "Duplicate record state preserved"
    )

    check(
        record.get_state() == ChunkState.State.ACTIVE,
        "Original chunk remains active"
    )

    parent.free()

    finish()


func create_test_scene() -> PackedScene:
    var scene_root := Node3D.new()

    var geometry := MeshInstance3D.new()
    geometry.name = "Geometry"
    geometry.mesh = BoxMesh.new()

    scene_root.add_child(geometry)
    geometry.owner = scene_root

    var collision := StaticBody3D.new()
    collision.name = "Collision"

    scene_root.add_child(collision)
    collision.owner = scene_root

    var shape := CollisionShape3D.new()
    shape.name = "Shape"
    shape.shape = BoxShape3D.new()

    collision.add_child(shape)
    shape.owner = scene_root

    var scene := PackedScene.new()
    var result := scene.pack(scene_root)

    scene_root.free()

    assert(result == OK)

    return scene


func create_invalid_scene() -> PackedScene:
    var scene_root := Node.new()
    var scene := PackedScene.new()
    var result := scene.pack(scene_root)

    scene_root.free()

    assert(result == OK)

    return scene


func finish() -> void:
    print("[ChunkLoader] Passed: ", passed, " | Failed: ", failed)

    quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
