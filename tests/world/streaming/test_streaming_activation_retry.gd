extends SceneTree

const ChunkConfig = preload(
    "res://scripts/world/streaming/chunk_config.gd"
)

const ChunkState = preload(
    "res://scripts/world/streaming/chunk_state.gd"
)

const ChunkRegistry = preload(
    "res://scripts/world/streaming/chunk_registry.gd"
)

const ObserverRegistry = preload(
    "res://scripts/world/streaming/observer_registry.gd"
)

const ChunkCatalog = preload(
    "res://scripts/world/streaming/chunk_catalog.gd"
)

const ChunkLoader = preload(
    "res://scripts/world/streaming/chunk_loader.gd"
)

const StreamingManager = preload(
    "res://scripts/world/streaming/streaming_manager.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var config := ChunkConfig.new()
    var registry := ChunkRegistry.new()
    var observers := ObserverRegistry.new()
    var catalog := ChunkCatalog.new()
    var loader := ChunkLoader.new()

    var manager := StreamingManager.new(
        config,
        registry,
        observers,
        catalog,
        loader
    )

    manager.max_loads_per_update = 2
    manager.max_activations_per_update = 1

    var parent := Node3D.new()
    root.add_child(parent)

    var a := Vector2i.ZERO
    var b := Vector2i(2, 0)

    var record_a := registry.register_chunk(a)
    var record_b := registry.register_chunk(b)

    check(record_a.pin(&"mission_a"), "Region A pinned")
    check(record_b.pin(&"mission_b"), "Region B pinned")

    var template := Node3D.new()
    var scene := PackedScene.new()
    var pack_result := scene.pack(template)
    template.free()

    check(pack_result == OK, "Scene packed")

    check(
        catalog.register_scene(a, scene),
        "Region A registered"
    )

    check(
        catalog.register_scene(b, scene),
        "Region B registered"
    )

    # Update 1: load both regions.
    var first := manager.update(parent)

    check(first["accepted"], "Initial update accepted")

    check(
        first["loaded"].size() == 2,
        "Both regions loaded"
    )

    check(
        record_a.get_state() == ChunkState.State.LOADED,
        "Region A loaded"
    )

    check(
        record_b.get_state() == ChunkState.State.LOADED,
        "Region B loaded"
    )

    var token := record_a.acquire_transition_lock()

    check(token != null, "Region A transition locked")

    # Update 2: activation of A fails.
    var second := manager.update(parent)

    check(
        second["activation_attempts"] == 1,
        "Activation budget respected"
    )

    check(
        second["activation_failed"].has(a),
        "Locked region activation fails"
    )

    check(
        second["deferred_activations"].has(b),
        "Region B initially deferred"
    )

    check(
        record_a.get_state() == ChunkState.State.LOADED,
        "Failed activation preserves loaded state"
    )

    check(
        loader.get_instance_count() == 2,
        "Loaded instances preserved"
    )

    check(
        parent.get_child_count() == 0,
        "Failed activation creates no attached nodes"
    )

    # Update 3: A waits while B activates.
    var third := manager.update(parent)

    check(
        third["retry_deferred_activations"].has(a),
        "Region A activation cooldown respected"
    )

    check(
        third["activation_attempts"] == 1,
        "Cooldown does not consume budget"
    )

    check(
        third["activated"].has(b),
        "Independent region activated"
    )

    check(
        record_b.get_state() == ChunkState.State.ACTIVE,
        "Region B active"
    )

    # Update 4: A fails again.
    var fourth := manager.update(parent)

    check(
        fourth["activation_failed"].has(a),
        "Region A retried after cooldown"
    )

    check(
        fourth["activation_attempts"] == 1,
        "Retry consumes one activation attempt"
    )

    check(
        record_a.release_transition_lock(token),
        "Region A transition unlocked"
    )

    # Updates 5 and 6: progressive cooldown.
    for index in range(2):
        var report := manager.update(parent)

        check(
            report["retry_deferred_activations"].has(a),
            "Progressive cooldown %d respected" % index
        )

        check(
            report["activation_attempts"] == 0,
            "Cooldown consumes no activation budget"
        )

        check(
            record_b.get_state() == ChunkState.State.ACTIVE,
            "Independent region remains active"
        )

    # Update 7: A recovers.
    var seventh := manager.update(parent)

    check(
        seventh["activated"].has(a),
        "Recovered region activated"
    )

    check(
        record_a.get_state() == ChunkState.State.ACTIVE,
        "Region A active"
    )

    check(
        record_b.get_state() == ChunkState.State.ACTIVE,
        "Region B still active"
    )

    check(
        loader.get_instance_count() == 2,
        "Exactly two loaded instances"
    )

    check(
        parent.get_child_count() == 2,
        "No duplicate attached nodes"
    )

    check(
        record_a.get_pin_count() == 1,
        "Region A mission pin preserved"
    )

    check(
        record_b.get_pin_count() == 1,
        "Region B mission pin preserved"
    )

    # Simulate external loss after successful activation.
    var instance_a := loader.get_instance(a)

    check(
        instance_a != null,
        "Active region instance available"
    )

    if instance_a != null:
        instance_a.free()

        # Update 8: reload without inherited load cooldown.
        var eighth := manager.update(parent)

        check(
            eighth["loaded"].has(a),
            "Missing region reloaded immediately"
        )

        check(
            record_a.get_state() == ChunkState.State.LOADED,
            "Recovered instance loaded"
        )

        # Update 9: previous activation failures were cleared.
        var ninth := manager.update(parent)

        check(
            ninth["activated"].has(a),
            "Recovered region activates without old cooldown"
        )

        check(
            record_a.get_pin_count() == 1,
            "Mission pin survives recovery"
        )

        check(
            parent.get_child_count() == 2,
            "Physical instance count restored"
        )

    parent.free()

    print(
        "[StreamingActivationRetry] Passed: ",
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
