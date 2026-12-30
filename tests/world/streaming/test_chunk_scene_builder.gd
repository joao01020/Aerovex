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

const ChunkSceneBuilder = preload(
    "res://scripts/world/streaming/chunk_scene_builder.gd"
)

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    call_deferred("run_tests")


func run_tests() -> void:
    var config := ChunkConfig.new()
    var builder := ChunkSceneBuilder.new()
    var loader := ChunkLoader.new()

    var source := Node3D.new()
    var destination := Node3D.new()

    root.add_child(source)
    root.add_child(destination)

    var a := Vector2i(2, 1)
    var b := Vector2i(-2, -3)

    var material := StandardMaterial3D.new()
    material.albedo_color = Color.RED

    var geometry := create_visual(
        "Geometry",
        a,
        config.chunk_to_center(a) + Vector3(2, 3, 4),
        material
    )

    var windows := create_visual(
        "Windows",
        a,
        config.chunk_to_center(a) + Vector3(-2, 5, 1),
        material
    )

    var negative := create_visual(
        "NegativeRegion",
        b,
        config.chunk_to_center(b) + Vector3(1, 2, -3),
        material
    )

    var global_visual := create_visual(
        "GlobalGeometry",
        Vector2i.ZERO,
        Vector3.ZERO,
        material
    )

    global_visual.set_meta("global_batch", true)

    var unclassified := create_visual(
        "Unclassified",
        Vector2i.ZERO,
        Vector3.ZERO,
        material
    )

    unclassified.remove_meta("chunk_coordinate")

    var invalid := MultiMeshInstance3D.new()
    invalid.name = "Invalid"
    invalid.set_meta("chunk_coordinate", Vector2i(9, 9))

    var collision := StaticBody3D.new()
    collision.name = "Collision"
    collision.set_meta("chunk_coordinate", a)

    for visual in [
        geometry,
        windows,
        negative,
        global_visual,
        unclassified,
        invalid,
        collision
    ]:
        source.add_child(visual)

    geometry.rotation.y = 0.5
    geometry.scale = Vector3(1.2, 1.0, 0.8)

    var original_transform := geometry.transform
    var original_position := geometry.global_position

    check(
        builder.build_scenes(null, config).is_empty(),
        "Null source rejected"
    )

    check(
        builder.build_scenes(source, null).is_empty(),
        "Null configuration rejected"
    )

    var scenes := builder.build_scenes(source, config)

    check(
        scenes.size() == 2,
        "Exactly two regional scenes created"
    )

    check(scenes.has(a), "Positive coordinate preserved")
    check(scenes.has(b), "Negative coordinate preserved")

    check(
        not scenes.has(Vector2i.ZERO),
        "Global and unclassified visuals excluded"
    )

    check(
        not scenes.has(Vector2i(9, 9)),
        "Visual without MultiMesh excluded"
    )

    check(
        source.get_child_count() == 7,
        "Original source children preserved"
    )

    check(
        geometry.transform.is_equal_approx(original_transform),
        "Original transform unchanged"
    )

    check(
        geometry.get_parent() == source,
        "Original visual remains attached"
    )

    if not scenes.has(a) or not scenes.has(b):
        source.free()
        destination.free()
        finish()
        return

    var scene_a := scenes[a] as PackedScene
    var scene_b := scenes[b] as PackedScene

    var record_a := ChunkRecord.new(a)
    var record_b := ChunkRecord.new(b)

    var loaded_a := loader.load_chunk(
        record_a,
        scene_a,
        config
    )

    var loaded_b := loader.load_chunk(
        record_b,
        scene_b,
        config
    )

    check(loaded_a, "Positive region loaded")
    check(loaded_b, "Negative region loaded")

    if not loaded_a or not loaded_b:
        source.free()
        destination.free()
        finish()
        return

    var activated_a := loader.activate_chunk(
        record_a,
        destination
    )

    var activated_b := loader.activate_chunk(
        record_b,
        destination
    )

    check(activated_a, "Positive region activated")
    check(activated_b, "Negative region activated")

    if not activated_a or not activated_b:
        source.free()
        destination.free()
        finish()
        return

    var chunk_a := loader.get_instance(a)
    var chunk_b := loader.get_instance(b)

    check(
        chunk_a.get_child_count() == 2,
        "Geometry and windows grouped together"
    )

    check(
        chunk_b.get_child_count() == 1,
        "Negative region contains one visual"
    )

    check(
        chunk_a.position.is_equal_approx(
            config.chunk_to_center(a)
        ),
        "Positive chunk center correct"
    )

    check(
        chunk_b.position.is_equal_approx(
            config.chunk_to_center(b)
        ),
        "Negative chunk center correct"
    )

    var copied_geometry := chunk_a.get_node_or_null(
        "Geometry"
    ) as MultiMeshInstance3D

    var copied_windows := chunk_a.get_node_or_null(
        "Windows"
    ) as MultiMeshInstance3D

    var copied_negative := chunk_b.get_node_or_null(
        "NegativeRegion"
    ) as MultiMeshInstance3D

    check(
        copied_geometry != null,
        "Geometry present in packed scene"
    )

    check(
        copied_windows != null,
        "Windows present in packed scene"
    )

    check(
        copied_negative != null,
        "Negative region visual present"
    )

    if (
        copied_geometry == null
        or copied_windows == null
        or copied_negative == null
    ):
        source.free()
        destination.free()
        finish()
        return

    check(
        copied_geometry != geometry,
        "Visual nodes are independent"
    )

    check(
        copied_geometry.multimesh == geometry.multimesh,
        "MultiMesh resource shared"
    )

    check(
        copied_geometry.material_override == material,
        "Material resource shared"
    )

    check(
        copied_geometry.multimesh.mesh == geometry.multimesh.mesh,
        "Mesh resource shared"
    )

    check(
        copied_geometry.multimesh.instance_count == 2,
        "MultiMesh instance count preserved"
    )

    check(
        copied_geometry.multimesh.get_instance_transform(1)
            .is_equal_approx(
                geometry.multimesh.get_instance_transform(1)
            ),
        "Instance transform preserved"
    )

    check(
        copied_geometry.position.is_equal_approx(
            Vector3(2, 3, 4)
        ),
        "Regional local position correct"
    )

    check(
        copied_geometry.global_position.is_equal_approx(
            original_position
        ),
        "Original global position preserved"
    )

    check(
        copied_geometry.global_transform.is_equal_approx(
            geometry.global_transform
        ),
        "Complete global transform preserved"
    )

    check(
        copied_windows.global_position.is_equal_approx(
            windows.global_position
        ),
        "Window position preserved"
    )

    check(
        copied_negative.global_position.is_equal_approx(
            negative.global_position
        ),
        "Negative coordinate position preserved"
    )

    check(
        copied_geometry.get_meta("chunk_coordinate") == a,
        "Regional metadata preserved"
    )

    check(
        copied_geometry.cast_shadow == geometry.cast_shadow,
        "Shadow configuration preserved"
    )

    check(
        record_a.get_state() == ChunkState.State.ACTIVE,
        "Positive region active"
    )

    check(
        record_b.get_state() == ChunkState.State.ACTIVE,
        "Negative region active"
    )

    check(
        loader.get_instance_count() == 2,
        "Correct loaded instance count"
    )

    check(
        destination.get_child_count() == 2,
        "Correct world chunk count"
    )

    check(
        collision.get_parent() == source,
        "Collision remains outside streaming"
    )

    check(
        global_visual.get_parent() == source,
        "Global geometry remains untouched"
    )

    source.free()
    destination.free()

    finish()


func create_visual(
    visual_name: String,
    coordinate: Vector2i,
    visual_position: Vector3,
    material: Material
) -> MultiMeshInstance3D:
    var visual := MultiMeshInstance3D.new()

    visual.name = visual_name
    visual.position = visual_position
    visual.material_override = material

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    visual.set_meta("chunk_coordinate", coordinate)

    var multimesh := MultiMesh.new()

    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = BoxMesh.new()
    multimesh.instance_count = 2

    multimesh.set_instance_transform(
        0,
        Transform3D.IDENTITY
    )

    multimesh.set_instance_transform(
        1,
        Transform3D(
            Basis.IDENTITY,
            Vector3(2, 0, 1)
        )
    )

    visual.multimesh = multimesh

    return visual


func finish() -> void:
    print(
        "[ChunkSceneBuilder] Passed: ",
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
