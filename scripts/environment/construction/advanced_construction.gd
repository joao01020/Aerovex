extends "res://scripts/environment/construction/construction_site.gd"

const ADVANCED_FLOORS: int = 7
const FINISHED_FLOORS: int = 4

const BUILD_WIDTH: float = 14.0
const BUILD_DEPTH: float = 10.0
const BUILD_Z: float = -0.6

var advanced_flat_material: StandardMaterial3D
signal startup_geometry_finished
signal prewarm_progress_changed(value: float)
var startup_geometry_complete := false


func _startup_checkpoint() -> void:
    var city := get_parent()
    if city != null and city.has_method("startup_render_checkpoint"):
        await city.call("startup_render_checkpoint")


func _ready() -> void:
    collision_body = StaticBody3D.new()
    collision_body.name = "AdvancedConstructionCollision"
    add_child(collision_body)

    create_materials()
    await _startup_checkpoint()

    add_material("finished_wall", Color("#858a8e"))
    add_material("crane", Color("#d0a331"))

    var glass := StandardMaterial3D.new()
    glass.albedo_color = Color("#203849")
    glass.roughness = 0.28
    glass.metallic = 0.25

    materials["facade_glass"] = glass

    create_large_structure()
    await _startup_checkpoint()
    create_large_stairs()
    await _startup_checkpoint()
    create_finished_facades()
    await _startup_checkpoint()
    await create_scoped_construction_details()
    create_facade_details()
    await _startup_checkpoint()

    create_fences()
    await _startup_checkpoint()
    create_gate()
    await _startup_checkpoint()
    create_supplies()
    await _startup_checkpoint()
    create_admin_container()
    await _startup_checkpoint()
    create_container_details()
    await _startup_checkpoint()
    create_work_lights()
    await _startup_checkpoint()

    if "--disable-advanced-collision-regions" not in OS.get_cmdline_user_args():
        partition_advanced_collisions()
        await _startup_checkpoint()

    if "--disable-advanced-color-batching" not in OS.get_cmdline_user_args():
        build_advanced_color_batches(
            groups,
            "Construction",
            null,
            "--enable-advanced-regional-batching" in OS.get_cmdline_user_args()
        )

    await _startup_checkpoint()
    flush_advanced_batches()
    await _startup_checkpoint()


    call_deferred("bind_site_lights")

    if (
        "--disable-advanced-construction-occluders" not in OS.get_cmdline_user_args()
        and "--disable-occlusion-culling" not in OS.get_cmdline_user_args()
    ):
        create_advanced_occluders()

    print("[AdvancedConstruction] Floors: ", ADVANCED_FLOORS)
    print("[AdvancedConstruction] Finished facade levels: ", FINISHED_FLOORS)

    startup_geometry_complete = true
    startup_geometry_finished.emit()


func create_large_structure() -> void:
    for level in range(ADVANCED_FLOORS + 1):
        var y := float(level) * FLOOR_HEIGHT + 0.12

        if level == 0:
            add_box(
                "concrete",
                Vector3(0, y, BUILD_Z),
                Vector3(BUILD_WIDTH, 0.24, BUILD_DEPTH),
                true
            )
        else:
            create_open_slab(
                BUILD_WIDTH,
                BUILD_DEPTH,
                BUILD_Z,
                y
            )

    # Continuous columns with inset exterior faces.
    var column_height := (
        float(ADVANCED_FLOORS) * FLOOR_HEIGHT - 0.24
    )

    for index in range(4):
        var x := lerpf(
            -BUILD_WIDTH * 0.5 + 0.25,
            BUILD_WIDTH * 0.5 - 0.25,
            float(index) / 3.0
        )

        for side in [-1.0, 1.0]:
            add_box(
                "concrete",
                Vector3(
                    x,
                    0.24 + column_height * 0.5,
                    BUILD_Z + float(side) * 4.75
                ),
                Vector3(0.48, column_height, 0.48),
                true
            )

    print("[AdvancedConstruction] Columns optimized: 56 -> 8")

    for level in range(ADVANCED_FLOORS):
        var base := float(level) * FLOOR_HEIGHT

        for side in [-1.0, 1.0]:
            add_box(
                "concrete",
                Vector3(
                    0,
                    base + FLOOR_HEIGHT - 0.20,
                    BUILD_Z + float(side) * 4.75
                ),
                Vector3(BUILD_WIDTH - 0.04, 0.40, 0.35),
                true
            )

    # Exposed roof reinforcement.
    for side_x in [-1.0, 1.0]:
        for side_z in [-1.0, 1.0]:
            for offset in [-0.12, 0.12]:
                add_box(
                    "steel",
                    Vector3(
                        float(side_x) * 6.75 + float(offset),
                        ADVANCED_FLOORS * FLOOR_HEIGHT + 0.6,
                        BUILD_Z + float(side_z) * 4.75
                    ),
                    Vector3(0.03, 1.1, 0.03)
                )


func create_large_stairs() -> void:
    var stair_x := BUILD_WIDTH * 0.23
    var start_z := BUILD_Z - STAIR_RUN * 0.5

    var rise := FLOOR_HEIGHT / float(STAIR_STEPS)
    var tread := STAIR_RUN / float(STAIR_STEPS)

    for level in range(ADVANCED_FLOORS):
        var base := float(level) * FLOOR_HEIGHT + 0.24

        for step in range(STAIR_STEPS):
            add_box(
                "concrete",
                Vector3(
                    stair_x,
                    base + (float(step) + 0.5) * rise,
                    start_z + (float(step) + 0.5) * tread
                ),
                Vector3(STAIR_WIDTH, rise, tread)
            )

        create_stair_collision(
            stair_x,
            base,
            start_z
        )


func create_finished_facades() -> void:
    var bay_width: float = BUILD_WIDTH / 5.0

    for level in range(FINISHED_FLOORS):
        var base := float(level) * FLOOR_HEIGHT + 0.24

        for side in [-1.0, 1.0]:
            var z := BUILD_Z + float(side) * BUILD_DEPTH * 0.5

            for bay in range(5):
                # Main entrance remains open.
                if level == 0 and side == 1.0 and bay == 2:
                    continue

                var x := (
                    -BUILD_WIDTH * 0.5
                    + (float(bay) + 0.5) * bay_width
                )

                add_box(
                    "finished_wall",
                    Vector3(x, base + 0.40, z),
                    Vector3(bay_width, 0.80, 0.18)
                )

                add_box(
                    "finished_wall",
                    Vector3(x, base + 2.79, z),
                    Vector3(bay_width, 0.58, 0.18)
                )

                add_box(
                    "finished_wall",
                    Vector3(
                        x - bay_width * 0.5 + 0.12,
                        base + 1.65,
                        z
                    ),
                    Vector3(0.24, 1.90, 0.18)
                )

                add_box(
                    "facade_glass",
                    Vector3(
                        x + 0.06,
                        base + 1.70,
                        z + float(side) * 0.015
                    ),
                    Vector3(bay_width - 0.24, 1.80, 0.08)
                )

    # Side facade panels.
    var facade_height := FINISHED_FLOORS * FLOOR_HEIGHT

    for side in [-1.0, 1.0]:
        add_box(
            "finished_wall",
            Vector3(
                float(side) * BUILD_WIDTH * 0.5,
                (facade_height - 0.02) * 0.5 + 0.24,
                BUILD_Z
            ),
            Vector3(
                0.20,
                facade_height - 0.02,
                BUILD_DEPTH - 0.18
            ),
            true
        )

    # Rear facade collision.
    add_collision(
        Vector3(
            0,
            facade_height * 0.5 + 0.24,
            BUILD_Z - BUILD_DEPTH * 0.5
        ),
        Vector3(BUILD_WIDTH, facade_height, 0.18)
    )

    # Front entrance collision sections.
    for side in [-1.0, 1.0]:
        add_collision(
            Vector3(
                float(side) * 4.2,
                FLOOR_HEIGHT * 0.5 + 0.24,
                BUILD_Z + BUILD_DEPTH * 0.5
            ),
            Vector3(5.6, FLOOR_HEIGHT, 0.18)
        )

    add_collision(
        Vector3(
            0,
            FLOOR_HEIGHT * 2.5 + 0.24,
            BUILD_Z + BUILD_DEPTH * 0.5
        ),
        Vector3(BUILD_WIDTH, FLOOR_HEIGHT * 3.0, 0.18)
    )

    # Masonry on unfinished upper floors.
    for level in range(FINISHED_FLOORS, ADVANCED_FLOORS):
        create_brick_wall(
            Vector3(
                -4.5,
                float(level) * FLOOR_HEIGHT + 0.24,
                BUILD_Z - 4.6
            ),
            3.4,
            5
        )


func create_upper_scaffolding() -> void:
    var inner: float = 7.1
    var outer: float = 8.3

    var height := ADVANCED_FLOORS * FLOOR_HEIGHT + 1.1

    for side in [inner, outer]:
        for index in range(6):
            var z := BUILD_Z - 5.0 + float(index) * 2.0

            add_box(
                "steel",
                Vector3(float(side), height * 0.5, z),
                Vector3(0.09, height, 0.09)
            )

    for level in range(FINISHED_FLOORS, ADVANCED_FLOORS + 1):
        var y := float(level) * FLOOR_HEIGHT + 0.18

        add_box(
            "wood",
            Vector3(7.7, y, BUILD_Z),
            Vector3(1.2, 0.12, BUILD_DEPTH),
            true
        )

        for rail in [0.55, 1.10]:
            add_box(
                "steel",
                Vector3(outer, y + float(rail), BUILD_Z),
                Vector3(0.07, 0.07, BUILD_DEPTH),
                true
            )


func create_tower_crane() -> void:
    var base := Vector3(8.5, 0, -6.7)

    add_box(
        "concrete",
        base + Vector3(0, 0.20, 0),
        Vector3(1.4, 0.40, 1.4),
        true
    )

    for x in [-0.35, 0.35]:
        for z in [-0.35, 0.35]:
            add_box(
                "crane",
                base + Vector3(float(x), 13.5, float(z)),
                Vector3(0.10, 27.0, 0.10)
            )

    for segment in range(9):
        var y := float(segment) * 3.0

        for side in [-0.35, 0.35]:
            var z := float(side)

            add_crane_bar(
                base + Vector3(-0.35, y, z),
                base + Vector3(0.35, y + 3.0, z)
            )

            add_crane_bar(
                base + Vector3(0.35, y, z),
                base + Vector3(-0.35, y + 3.0, z)
            )

    # Horizontal crane boom.
    add_box(
        "crane",
        base + Vector3(-7.5, 27.0, 0),
        Vector3(18.0, 0.35, 0.35)
    )

    add_box(
        "crane",
        base + Vector3(-7.5, 28.0, 0),
        Vector3(18.0, 0.12, 0.12)
    )

    for index in range(9):
        var x := -16.5 + float(index) * 2.0

        add_crane_bar(
            base + Vector3(x, 27.0, 0),
            base + Vector3(x + 2.0, 28.0, 0)
        )

    # Counterweight.
    add_box(
        "concrete",
        base + Vector3(1.0, 26.5, 0),
        Vector3(0.75, 1.20, 0.70)
    )

    # Static cable and hook.
    add_box(
        "steel",
        base + Vector3(-9.5, 24.8, 0),
        Vector3(0.025, 4.4, 0.025)
    )

    add_box(
        "steel",
        base + Vector3(-9.5, 22.5, 0),
        Vector3(0.16, 0.30, 0.16)
    )

    print("[AdvancedConstruction] Static tower crane created.")


func add_crane_bar(a: Vector3, b: Vector3) -> void:
    var direction := b - a

    if not groups.has("crane"):
        groups["crane"] = []

    var basis := Basis(
        Quaternion(Vector3.UP, direction.normalized())
    ) * Basis.from_scale(
        Vector3(0.075, direction.length(), 0.075)
    )

    groups["crane"].append(
        Transform3D(basis, (a + b) * 0.5)
    )


func create_crane_details() -> void:
    var base := Vector3(8.5, 0, -6.7)

    # Lateral mast reinforcement.
    for segment in range(9):
        var y := float(segment) * 3.0

        for side in [-0.35, 0.35]:
            var x := float(side)

            add_crane_bar(
                base + Vector3(x, y, -0.35),
                base + Vector3(x, y + 3.0, 0.35)
            )

    # Operator cabin.
    add_box(
        "crane",
        base + Vector3(-0.65, 26.30, 0.60),
        Vector3(0.95, 1.35, 0.95)
    )

    add_box(
        "facade_glass",
        base + Vector3(-0.65, 26.43, 1.09),
        Vector3(0.76, 0.82, 0.035)
    )

    add_box(
        "steel",
        base + Vector3(-0.65, 27.02, 0.60),
        Vector3(1.05, 0.10, 1.05)
    )

    # Cabin platform.
    add_box(
        "steel",
        base + Vector3(-0.65, 25.55, 0.60),
        Vector3(1.20, 0.12, 1.20)
    )

    # Trolley and pulley assembly.
    add_box(
        "steel",
        base + Vector3(-9.5, 26.70, 0),
        Vector3(0.65, 0.38, 0.50)
    )

    for side in [-1.0, 1.0]:
        add_box(
            "steel",
            base + Vector3(-9.5, 26.63, float(side) * 0.25),
            Vector3(0.30, 0.30, 0.09)
        )

    # Counterweight details.
    for index in range(3):
        add_box(
            "steel",
            base + Vector3(1.0, 26.10 + float(index) * 0.40, 0.36),
            Vector3(0.70, 0.045, 0.055)
        )

    print("[AdvancedConstruction] Crane details created.")


func create_scaffold_details() -> void:
    var outer: float = 8.3

    for level in range(ADVANCED_FLOORS):
        var base := float(level) * FLOOR_HEIGHT

        for segment in range(5):
            var z := BUILD_Z - 5.0 + float(segment) * 2.0

            if (segment + level) % 2 == 0:
                add_detail_bar(
                    "steel",
                    Vector3(outer, base + 0.20, z),
                    Vector3(
                        outer,
                        base + FLOOR_HEIGHT - 0.20,
                        z + 2.0
                    ),
                    0.055
                )
            else:
                add_detail_bar(
                    "steel",
                    Vector3(outer, base + 0.20, z + 2.0),
                    Vector3(
                        outer,
                        base + FLOOR_HEIGHT - 0.20,
                        z
                    ),
                    0.055
                )

    # Platform supports and safety toe boards.
    for level in range(FINISHED_FLOORS, ADVANCED_FLOORS + 1):
        var y := float(level) * FLOOR_HEIGHT + 0.18

        add_box(
            "wood",
            Vector3(8.23, y + 0.1675, BUILD_Z),
            Vector3(0.08, 0.215, BUILD_DEPTH - 0.02)
        )

        for index in range(6):
            var z := BUILD_Z - 5.0 + float(index) * 2.0

            add_box(
                "steel",
                Vector3(7.7, y - 0.12, z),
                Vector3(1.30, 0.10, 0.10)
            )

    print("[AdvancedConstruction] Scaffold details created.")


func add_detail_bar(
    key: String,
    a: Vector3,
    b: Vector3,
    thickness: float
) -> void:
    var direction := b - a

    if not groups.has(key):
        groups[key] = []

    var basis := (
        Basis(
            Quaternion(Vector3.UP, direction.normalized())
        )
        * Basis.from_scale(
            Vector3(
                thickness,
                direction.length(),
                thickness
            )
        )
    )

    groups[key].append(
        Transform3D(basis, (a + b) * 0.5)
    )


func create_facade_details() -> void:
    var bay_width := BUILD_WIDTH / 5.0

    for level in range(FINISHED_FLOORS):
        var base := float(level) * FLOOR_HEIGHT + 0.24

        for side in [-1.0, 1.0]:
            var z := BUILD_Z + float(side) * (
                BUILD_DEPTH * 0.5 + 0.11
            )

            for bay in range(5):
                if level == 0 and side == 1.0 and bay == 2:
                    continue

                var x := (
                    -BUILD_WIDTH * 0.5
                    + (float(bay) + 0.5) * bay_width
                )

                # Vertical window mullion.
                add_box(
                    "steel",
                    Vector3(x, base + 1.70, z),
                    Vector3(0.045, 1.80, 0.06)
                )

            # Preserve the main entrance.
            if level > 0 or side == -1.0:
                for y in [0.80, 2.60]:
                    add_box(
                        "steel",
                        Vector3(0, base + float(y), z),
                        Vector3(BUILD_WIDTH, 0.065, 0.075)
                    )

        # Visually finished side windows.
        for side in [-1.0, 1.0]:
            var x := float(side) * (
                BUILD_WIDTH * 0.5 + 0.13
            )

            for bay in range(4):
                var z := (
                    BUILD_Z - BUILD_DEPTH * 0.5
                    + (float(bay) + 0.5) * 2.5
                )

                add_box(
                    "facade_glass",
                    Vector3(x, base + 1.70, z),
                    Vector3(0.055, 1.75, 2.10)
                )

                add_box(
                    "steel",
                    Vector3(x + float(side) * 0.04, base + 1.70, z),
                    Vector3(0.065, 1.75, 0.05)
                )

    print("[AdvancedConstruction] Facade details created.")


func flush_advanced_batches() -> void:
    if "--enable-advanced-regional-batching" not in OS.get_cmdline_user_args():
        flush_batches()
        return

    const BAND_HEIGHT: float = 9.3

    var total_batches: int = 0
    var total_instances: int = 0

    for key in groups:
        var transforms: Array = groups[key]
        var regions: Dictionary = {}

        var split_enabled: bool = (
            transforms.size() >= 24
            and key in [
                "concrete",
                "steel",
                "finished_wall",
                "facade_glass",
                "wood",
                "brick"
            ]
        )

        for value in transforms:
            var pose: Transform3D = value
            var region: String = "global"

            if split_enabled:
                var span := (
                    absf(pose.basis.x.y)
                    + absf(pose.basis.y.y)
                    + absf(pose.basis.z.y)
                )

                if span <= BAND_HEIGHT:
                    region = str(
                        floori(pose.origin.y / BAND_HEIGHT)
                    )

            if not regions.has(region):
                regions[region] = []

            regions[region].append(pose)

        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE
        mesh.material = materials[key]

        for region in regions:
            var instances: Array = regions[region]

            var multimesh := MultiMesh.new()
            multimesh.transform_format = MultiMesh.TRANSFORM_3D
            multimesh.mesh = mesh
            multimesh.instance_count = instances.size()

            for i in range(instances.size()):
                multimesh.set_instance_transform(i, instances[i])

            var visual := MultiMeshInstance3D.new()

            visual.name = (
                "AdvancedBatch_"
                + str(key)
                + "_"
                + str(region)
            )

            visual.multimesh = multimesh

            visual.cast_shadow = (
                GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            )

            add_child(visual)

            total_batches += 1
            total_instances += instances.size()

    print(
        "[AdvancedRegionalBatch] Instances: ",
        total_instances,
        " | Batches: ",
        total_batches
    )

    groups.clear()


func create_advanced_occluders() -> void:
    var facade_height := (
        float(FINISHED_FLOORS) * FLOOR_HEIGHT
    )

    var shape := BoxOccluder3D.new()

    shape.size = Vector3(
        0.12,
        facade_height - 0.30,
        BUILD_DEPTH - 0.30
    )

    for side in [-1.0, 1.0]:
        var occluder := OccluderInstance3D.new()

        occluder.name = "ConstructionSideOccluder"
        occluder.occluder = shape

        occluder.position = Vector3(
            float(side) * BUILD_WIDTH * 0.5,
            facade_height * 0.5 + 0.24,
            BUILD_Z
        )

        add_child(occluder)

    print("[AdvancedConstruction] Side occluders: 2")


func create_scoped_construction_details() -> void:
    var snapshot := snapshot_batch_sizes()

    create_upper_scaffolding()
    create_scaffold_details()

    var scaffold := extract_scope(snapshot)

    snapshot = snapshot_batch_sizes()

    create_tower_crane()
    create_crane_details()

    var crane := extract_scope(snapshot)

    # Physics is independent of visual LOD.
    await _startup_checkpoint()
    create_scope_collisions(scaffold, false)
    await _startup_checkpoint()
    create_scope_collisions(crane, true)

    if "--disable-advanced-construction-hlod" not in OS.get_cmdline_user_args():
        await create_scope_hlod(scaffold, "Scaffold", 90.0)
        await _startup_checkpoint()
        await create_scope_hlod(crane, "Crane", 110.0)
    else:
        restore_scope(scaffold)
        restore_scope(crane)


func snapshot_batch_sizes() -> Dictionary:
    var snapshot: Dictionary = {}

    for key in groups:
        var parts: Array = groups[key]
        snapshot[key] = parts.size()

    return snapshot


func extract_scope(snapshot: Dictionary) -> Dictionary:
    var extracted: Dictionary = {}

    for key in groups.keys():
        var parts: Array = groups[key]
        var start := int(snapshot.get(key, 0))

        if parts.size() <= start:
            continue

        extracted[key] = parts.slice(start)
        parts.resize(start)

        if parts.is_empty():
            groups.erase(key)
        else:
            groups[key] = parts

    return extracted


func restore_scope(scope: Dictionary) -> void:
    for key in scope:
        if not groups.has(key):
            groups[key] = []

        groups[key].append_array(scope[key])


func create_scope_collisions(
    scope: Dictionary,
    crane: bool
) -> void:
    var added: int = 0

    for key in scope:
        for value in scope[key]:
            var pose: Transform3D = value
            var size := pose.basis.get_scale().abs()

            var longest := maxf(
                size.x,
                maxf(size.y, size.z)
            )

            if longest < 0.20:
                continue

            if crane:
                # Existing mast foundation collision.
                if key == "concrete" and size.y < 0.5:
                    continue

                # Cabin already has a structural envelope.
                if key == "facade_glass":
                    continue

            else:
                # Scaffold platforms already have collision.
                if key == "wood" and size.x > 0.10:
                    continue

                # Existing outer guardrail collisions.
                if (
                    key == "steel"
                    and size.x < 0.10
                    and size.y < 0.10
                    and size.z >= BUILD_DEPTH - 0.01
                ):
                    continue

            var shape := BoxShape3D.new()
            shape.size = size

            var collision := CollisionShape3D.new()
            collision.shape = shape

            collision.transform = Transform3D(
                pose.basis.orthonormalized(),
                pose.origin
            )

            collision_body.add_child(collision)
            added += 1

    print(
        "[AdvancedCollision] ",
        "Crane" if crane else "Scaffold",
        " | Added shapes: ",
        added
    )


func create_scope_hlod(
    scope: Dictionary,
    scope_name: String,
    distance: float
) -> void:
    var far_mesh := ArrayMesh.new()

    var near_count: int = 0
    var far_count: int = 0

    # Build distant proxy with fewer fine details.
    for key in scope:
        await _startup_checkpoint()
        var transforms: Array = scope[key]

        var tool := SurfaceTool.new()
        tool.begin(Mesh.PRIMITIVE_TRIANGLES)

        var unit_mesh := BoxMesh.new()
        unit_mesh.size = Vector3.ONE

        var kept: int = 0

        for i in range(transforms.size()):
            var pose: Transform3D = transforms[i]

            near_count += 1

            if not keep_distant_detail(key, pose, i):
                continue

            tool.append_from(unit_mesh, 0, pose)

            kept += 1
            far_count += 1

        if kept > 0:
            tool.set_material(materials[key])
            tool.commit(far_mesh)

    if far_count == 0:
        restore_scope(scope)
        return

    var proxy := MeshInstance3D.new()

    proxy.name = scope_name + "_HLOD"
    proxy.mesh = far_mesh

    proxy.visibility_range_begin = distance
    proxy.visibility_range_begin_margin = 6.0

    proxy.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(proxy)

    if "--disable-advanced-color-batching" not in OS.get_cmdline_user_args():
        build_advanced_color_batches(
            scope,
            scope_name,
            proxy,
            false
        )

    # Preserve original MultiMeshes as the near representation.
    for key in scope:
        await _startup_checkpoint()
        var transforms: Array = scope[key]

        if transforms.is_empty():
            continue

        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE
        mesh.material = materials[key]

        var multimesh := MultiMesh.new()

        multimesh.transform_format = MultiMesh.TRANSFORM_3D
        multimesh.mesh = mesh
        multimesh.instance_count = transforms.size()

        for i in range(transforms.size()):
            multimesh.set_instance_transform(i, transforms[i])

        var visual := MultiMeshInstance3D.new()

        visual.name = scope_name + "_Full_" + str(key)
        visual.multimesh = multimesh

        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        add_child(visual)

        # All near groups follow the same distant proxy.
        visual.visibility_parent = visual.get_path_to(proxy)

    print(
        "[AdvancedHLOD] ",
        scope_name,
        " | Full: ", near_count,
        " | Distant: ", far_count,
        " | Distance: ", distance
    )


func keep_distant_detail(
    key: String,
    pose: Transform3D,
    index: int
) -> bool:
    if key in ["concrete", "wood", "facade_glass"]:
        return true

    var size := pose.basis.get_scale().abs()

    var largest := maxf(
        size.x,
        maxf(size.y, size.z)
    )

    var smallest := minf(
        size.x,
        minf(size.y, size.z)
    )

    # Keep large structural elements.
    if smallest >= 0.08 or largest >= 7.0:
        return true

    # Retain alternate fine reinforcement bars.
    if largest >= 1.0:
        return index % 2 == 0

    # Omit very small distant accessories.
    return false


func partition_advanced_collisions() -> void:
    const CELL_SIZE: float = 6.0

    var regions: Dictionary = {}

    var moved: int = 0
    var independent: int = 0

    var shapes := collision_body.get_children()

    for child in shapes:
        if not child is CollisionShape3D:
            continue

        var collision := child as CollisionShape3D

        if collision.shape == null:
            continue

        var pose := collision.transform
        var separate := true

        if collision.shape is BoxShape3D:
            var box := collision.shape as BoxShape3D

            var dimensions := (
                pose.basis.x.abs() * box.size.x
                + pose.basis.y.abs() * box.size.y
                + pose.basis.z.abs() * box.size.z
            )

            separate = (
                maxf(
                    dimensions.x,
                    maxf(dimensions.y, dimensions.z)
                ) > CELL_SIZE
            )

        var key: String
        var center: Vector3

        if separate:
            key = "Independent_" + str(independent)
            center = pose.origin
            independent += 1

        else:
            var cell := Vector3i(
                floori(pose.origin.x / CELL_SIZE),
                floori(pose.origin.y / CELL_SIZE),
                floori(pose.origin.z / CELL_SIZE)
            )

            key = "%d_%d_%d" % [cell.x, cell.y, cell.z]

            center = (
                Vector3(cell) + Vector3.ONE * 0.5
            ) * CELL_SIZE

        var body: StaticBody3D

        if regions.has(key):
            body = regions[key] as StaticBody3D
        else:
            body = StaticBody3D.new()

            body.name = "ConstructionPhysics_" + key
            body.collision_layer = collision_body.collision_layer
            body.collision_mask = collision_body.collision_mask
            body.physics_material_override = (
                collision_body.physics_material_override
            )

            add_child(body)
            body.position = center

            regions[key] = body

        # Preserve the exact global collision transform.
        collision.reparent(body, true)
        moved += 1

    print(
        "[AdvancedPhysicsRegions] Shapes preserved: ",
        moved,
        " | Bodies: ",
        regions.size(),
        " | Independent large shapes: ",
        independent
    )


func build_advanced_color_batches(
    scope: Dictionary,
    prefix: String,
    proxy: GeometryInstance3D,
    regional: bool
) -> void:
    var buckets: Dictionary = {}

    for key in scope.keys():
        if key not in [
            "steel",
            "wood",
            "brick",
            "cement",
            "fence",
            "crane",
            "finished_wall"
        ]:
            continue

        var material := materials[key] as StandardMaterial3D

        if material == null:
            continue

        if material.albedo_texture != null:
            continue

        if material.emission_enabled:
            continue

        if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
            continue

        if not is_equal_approx(material.roughness, 0.9):
            continue

        if not is_zero_approx(material.metallic):
            continue

        var transforms: Array = scope[key]

        for value in transforms:
            var pose: Transform3D = value
            var region: String = "global"

            if (
                regional
                and transforms.size() >= 24
                and key in ["steel", "wood", "brick", "finished_wall"]
            ):
                var span := (
                    absf(pose.basis.x.y)
                    + absf(pose.basis.y.y)
                    + absf(pose.basis.z.y)
                )

                if span <= 9.3:
                    region = str(floori(pose.origin.y / 9.3))

            if not buckets.has(region):
                buckets[region] = {
                    "poses": [],
                    "colors": []
                }

            var packet: Dictionary = buckets[region]

            packet["poses"].append(pose)
            packet["colors"].append(material.albedo_color)

        scope.erase(key)

    if buckets.is_empty():
        return

    if advanced_flat_material == null:
        advanced_flat_material = StandardMaterial3D.new()

        advanced_flat_material.albedo_color = Color.WHITE
        advanced_flat_material.roughness = 0.9
        advanced_flat_material.vertex_color_use_as_albedo = true
        advanced_flat_material.vertex_color_is_srgb = true

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = advanced_flat_material

    var total: int = 0

    for region in buckets:
        var packet: Dictionary = buckets[region]

        var poses: Array = packet["poses"]
        var colors: Array = packet["colors"]

        var multimesh := MultiMesh.new()

        multimesh.transform_format = MultiMesh.TRANSFORM_3D
        multimesh.use_colors = true
        multimesh.mesh = mesh
        multimesh.instance_count = poses.size()

        for i in range(poses.size()):
            multimesh.set_instance_transform(i, poses[i])
            multimesh.set_instance_color(i, colors[i])

        var visual := MultiMeshInstance3D.new()

        visual.name = prefix + "_ColorBatch_" + str(region)
        visual.multimesh = multimesh

        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        add_child(visual)

        if is_instance_valid(proxy):
            visual.visibility_parent = visual.get_path_to(proxy)

        total += poses.size()

    print(
        "[AdvancedColorBatch] ",
        prefix,
        " | Instances: ", total,
        " | Batches: ", buckets.size()
    )


func prewarm_advanced_geometry() -> void:
    if DisplayServer.get_name() == "headless":
        return

    var startup := get_node_or_null("/root/StartupController")

    if startup == null or not startup.get("is_loading"):
        return

    var started := Time.get_ticks_msec()

    var originals: Array[GeometryInstance3D] = []

    for child in get_children():
        if child is MultiMeshInstance3D:
            if child.multimesh != null:
                originals.append(child)

        elif child is MeshInstance3D:
            if child.mesh != null:
                originals.append(child)

    var viewport := SubViewport.new()
    viewport.name = "TemporaryGeometryPrewarm"
    viewport.size = Vector2i(96, 96)
    viewport.own_world_3d = true

    viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

    add_child(viewport)

    var camera := Camera3D.new()

    camera.position = Vector3(27, 24, 36)
    camera.fov = 70.0
    camera.far = 120.0

    viewport.add_child(camera)
    camera.look_at(Vector3(0, 12, 0), Vector3.UP)
    camera.make_current()

    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-45, -35, 0)
    light.shadow_enabled = false

    viewport.add_child(light)

    var count: int = 0

    for original in originals:
        var clone: GeometryInstance3D

        if original is MultiMeshInstance3D:
            var copy := MultiMeshInstance3D.new()
            copy.multimesh = original.multimesh
            clone = copy

        else:
            var copy := MeshInstance3D.new()
            copy.mesh = original.mesh
            clone = copy

        clone.transform = original.transform
        clone.material_override = original.material_override

        clone.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        viewport.add_child(clone)

        viewport.render_target_update_mode = (
            SubViewport.UPDATE_ONCE
        )

        await RenderingServer.frame_post_draw

        clone.hide()
        clone.queue_free()

        count += 1
        prewarm_progress_changed.emit(float(count) / float(maxi(1, originals.size())))

        await get_tree().process_frame

    viewport.queue_free()

    print(
        "[AdvancedPrewarm] Incremental visuals: ",
        count,
        " | Time: ",
        Time.get_ticks_msec() - started,
        " ms"
    )


# Audio anchors follow the construction local transform.
func get_night_audio_positions() -> Array[Vector3]:
    return [
        Vector3(8.3, 2.0, BUILD_Z),
        Vector3(8.5, 0.0, -6.7) + Vector3(-9.5, 24.8, 0.0)
    ]
