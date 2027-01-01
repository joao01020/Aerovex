extends SceneTree

const Generator = preload(
    "res://scripts/environment/layout/urban_road_generator.gd"
)


func _initialize() -> void:
    call_deferred("run_test")


func run_test() -> void:
    var world := Node3D.new()
    root.add_child(world)

    Generator.new().generate(
        world,
        PackedVector2Array([
            Vector2(0, 0),
            Vector2(12, 0),
            Vector2(24, 5),
            Vector2(36, 5)
        ]),
        8.0
    )

    var failures := 0

    if world.get_child_count() != 3:
        failures += 1

    for child in world.get_children():
        var visual := child as MeshInstance3D

        if visual == null or visual.mesh == null:
            failures += 1
            continue

        if visual.mesh.get_surface_count() == 0:
            failures += 1
            continue

        print(
            "[PASS] Surface: ", visual.name,
            " | Vertices: ",
            visual.mesh.surface_get_array_len(0)
        )

    print("[UrbanRoadGenerator] Failures: ", failures)

    world.free()
    quit(0 if failures == 0 else 1)
