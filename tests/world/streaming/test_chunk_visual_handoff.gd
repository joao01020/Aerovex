extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const ChunkRecord = preload(
    "res://scripts/world/streaming/chunk_record.gd"
)

const ChunkLoader = preload(
    "res://scripts/world/streaming/chunk_loader.gd"
)

const ChunkSceneBuilder = preload(
    "res://scripts/world/streaming/chunk_scene_builder.gd"
)

const ChunkVisualHandoff = preload(
    "res://scripts/world/streaming/chunk_visual_handoff.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var config := ChunkConfig.new()
    var builder := ChunkSceneBuilder.new()
    var loader := ChunkLoader.new()
    var handoff := ChunkVisualHandoff.new()

    var world := Node3D.new()
    root.add_child(world)

    var city := Node3D.new()
    world.add_child(city)

    var destination := Node3D.new()
    city.add_child(destination)

    var a := Vector2i.ZERO
    var b := Vector2i(2, -1)

    var geometry := create_visual(city, config, a)
    var windows := create_visual(city, config, a)
    var distant := create_visual(city, config, b)

    windows.hide()

    var global_visual := create_visual(city, config, a)
    global_visual.set_meta("global_batch", true)

    var collision := StaticBody3D.new()
    city.add_child(collision)

    var scenes := builder.build_scenes(city, config)

    check(scenes.size() == 2, "Two regional scenes built")

    check(
        not handoff.initialize(null),
        "Invalid source rejected"
    )

    check(
        handoff.initialize(city),
        "Handoff initialized"
    )

    check(
        not handoff.initialize(city),
        "Repeated initialization rejected"
    )

    check(
        handoff.get_registered_region_count() == 2,
        "Two regions registered"
    )

    check(
        handoff.get_active_region_count() == 0,
        "No initial transfers"
    )

    check(geometry.visible, "Original geometry visible")
    check(not windows.visible, "Original hidden state preserved")
    check(distant.visible, "Distant geometry visible")

    check(
        not handoff.activate_region(a, null),
        "Null instance rejected"
    )

    var record_a := ChunkRecord.new(a)
    var record_b := ChunkRecord.new(b)

    check(
        loader.load_chunk(record_a, scenes[a], config),
        "Region A loaded"
    )

    var instance_a := loader.get_instance(a)

    check(
        not handoff.activate_region(a, instance_a),
        "Detached instance rejected"
    )

    check(
        geometry.visible,
        "Original preserved before activation"
    )

    instance_a.hide()

    check(
        loader.activate_chunk(record_a, destination),
        "Region A activated by loader"
    )

    check(
        not handoff.activate_region(b, instance_a),
        "Incorrect coordinate rejected"
    )

    var streamed_geometry := (
        instance_a.get_child(0) as MultiMeshInstance3D
    )

    var streamed_windows := (
        instance_a.get_child(1) as MultiMeshInstance3D
    )

    var original_resource := streamed_geometry.multimesh

    streamed_geometry.multimesh = MultiMesh.new()

    check(
        not handoff.activate_region(a, instance_a),
        "Incompatible resource rejected"
    )

    check(
        geometry.visible,
        "Failed transfer preserves original"
    )

    streamed_geometry.multimesh = original_resource

    check(
        handoff.activate_region(a, instance_a),
        "Region A transferred"
    )

    check(not geometry.visible, "Original geometry hidden")
    check(not windows.visible, "Original windows remain hidden")

    check(
        streamed_geometry.is_visible_in_tree(),
        "Streamed geometry visible"
    )

    check(
        not streamed_windows.is_visible_in_tree(),
        "Streamed windows preserve hidden state"
    )

    check(distant.visible, "Other region unaffected")
    check(global_visual.visible, "Global geometry unaffected")

    check(
        collision.get_parent() == city,
        "Collision remains attached"
    )

    check(
        handoff.is_region_active(a),
        "Region A marked as transferred"
    )

    check(
        not handoff.activate_region(a, instance_a),
        "Repeated transfer rejected"
    )

    check(
        handoff.get_active_region_count() == 1,
        "Exactly one transferred region"
    )

    check(
        handoff.reconcile() == 0,
        "Valid instance requires no recovery"
    )

    check(
        handoff.restore_region(a),
        "Explicit restoration succeeds"
    )

    check(geometry.visible, "Original geometry restored")
    check(not windows.visible, "Hidden windows restored correctly")
    check(not instance_a.visible, "Streamed instance hidden")

    check(
        not handoff.restore_region(a),
        "Repeated restoration rejected"
    )

    check(
        handoff.activate_region(a, instance_a),
        "Region A transferred again"
    )

    instance_a.free()

    check(
        handoff.reconcile() == 1,
        "Missing instance detected"
    )

    check(geometry.visible, "Original restored after instance loss")

    check(
        handoff.get_active_region_count() == 0,
        "Lost region removed from transfer registry"
    )

    check(
        loader.load_chunk(record_a, scenes[a], config),
        "Lost region reloaded"
    )

    instance_a = loader.get_instance(a)
    instance_a.hide()

    check(
        loader.activate_chunk(record_a, destination),
        "Reloaded region activated"
    )

    check(
        handoff.activate_region(a, instance_a),
        "Reloaded region transferred"
    )

    check(
        loader.load_chunk(record_b, scenes[b], config),
        "Region B loaded"
    )

    var instance_b := loader.get_instance(b)
    instance_b.hide()

    check(
        loader.activate_chunk(record_b, destination),
        "Region B activated"
    )

    check(
        handoff.activate_region(b, instance_b),
        "Region B transferred"
    )

    check(
        handoff.get_active_region_count() == 2,
        "Both regions transferred independently"
    )

    check(not distant.visible, "Region B original hidden")

    handoff.restore_all()

    check(geometry.visible, "Region A restored")
    check(distant.visible, "Region B restored")
    check(not windows.visible, "Hidden state preserved")

    check(
        not instance_a.visible and not instance_b.visible,
        "Both streamed instances hidden"
    )

    check(
        handoff.get_active_region_count() == 0,
        "Transfer registry cleared"
    )

    check(global_visual.visible, "Global geometry still visible")

    check(
        collision.get_parent() == city,
        "Collision still preserved"
    )

    world.free()

    print(
        "[ChunkVisualHandoff] Passed: ",
        passed,
        " | Failed: ",
        failed
    )

    quit(0 if failed == 0 else 1)


func create_visual(
    city: Node3D,
    config: ChunkConfig,
    coordinate: Vector2i
) -> MultiMeshInstance3D:
    var visual := MultiMeshInstance3D.new()
    var multimesh := MultiMesh.new()

    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = BoxMesh.new()
    multimesh.instance_count = 1

    multimesh.set_instance_transform(
        0,
        Transform3D.IDENTITY
    )

    visual.multimesh = multimesh
    visual.position = config.chunk_to_center(coordinate)
    visual.set_meta("chunk_coordinate", coordinate)

    city.add_child(visual)

    return visual


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
    else:
        failed += 1
        print("[FAIL] ", description)
