extends Node3D

const G = preload(
    "res://scripts/environment/subway/subway_geometry.gd"
)

const CONCRETE = preload(
    "res://assets/materials/environment/building_concrete.tres"
)

const FLOOR = preload(
    "res://assets/materials/environment/subway_floor.tres"
)

const STEPS = preload(
    "res://assets/materials/environment/concrete_worn.tres"
)


const METAL = preload(
    "res://assets/materials/environment/subway_metal.tres"
)

const CEILING = preload(
    "res://assets/materials/environment/subway_ceiling.tres"
)


const StationSign = preload(
    "res://scripts/environment/subway/station_sign.gd"
)


func _ready() -> void:
    var metal := METAL
    var rail_metal := G.material("#777f87")
    var dark := G.material("#292e33")
    var yellow := G.material("#e4c34c")
    var luminous := G.material("#e3edff", true)

    # Second staircase.
    G.stairs(
        self,
        Vector3(0, -4, 12),
        Vector3(0, -9, 22),
        3.6, 30, STEPS
    )

    # Exact corridor walls with vertical end faces.
    for side in [-1.0, 1.0]:
        var x_min: float = 1.8 if side > 0 else -2.1
        var x_max: float = 2.1 if side > 0 else -1.8

        G.sloped_solid(
            self,
            x_min, x_max,
            12.0, 22.0,
            -4.4, -9.4,
            4.1,
            CONCRETE,
            true, true
        )

        var rail := G.box(
            self,
            Vector3(side * 1.72, -5.5, 17),
            Vector3(0.06, 0.06, sqrt(125.0)),
            metal, false
        )

        rail.rotation.x = atan2(5.0, 10.0)

    # Ceiling aligned with the ticket hall.
    G.sloped_solid(
        self,
        -1.8, 1.8,
        12.0, 22.0,
        -0.6, -5.6,
        0.3,
        CEILING
    )

    # Continuous foundation below the stairs.
    G.sloped_solid(
        self,
        -1.8, 1.8,
        12.0, 22.0,
        -4.4, -9.4,
        0.2,
        CONCRETE
    )

    # Corridor lighting.
    for z in [14.0, 17.0, 20.0]:
        var floor_height: float = -4.0 - (float(z) - 12.0) * 0.5

        var fixture := G.box(
            self,
            Vector3(0, floor_height + 3.34, z),
            Vector3(1.8, 0.08, 0.18),
            luminous, false
        )

        fixture.rotation.x = atan2(5.0, 10.0)

        G.light(
            self,
            Vector3(0, floor_height + 2.8, z),
            1.2, 5.0
        )

    # Upper closure at the platform connection.
    G.box(
        self,
        Vector3(0, -5.1, 22.15),
        Vector3(4.2, 1.0, 0.3),
        CONCRETE
    )

    # Central platform.
    G.box(
        self, Vector3(0, -9.2, 42),
        Vector3(8, 0.4, 40), FLOOR
    )

    # Railway foundation.
    G.box(
        self, Vector3(0, -10.45, 42),
        Vector3(16, 0.5, 64), CONCRETE
    )

    # Station ceiling.
    G.box(
        self, Vector3(0, -4.8, 42),
        Vector3(16, 0.4, 40), CEILING
    )

    for side in [-1.0, 1.0]:
        # Outer station walls.
        G.box(
            self,
            Vector3(side * 8, -7.6, 42),
            Vector3(0.4, 5.6, 40),
            CONCRETE
        )

        # Platform safety markings.
        G.box(
            self,
            Vector3(side * 3.65, -8.985, 42),
            Vector3(0.25, 0.03, 40),
            yellow, false
        )

        # Platform front wall beside staircase.
        G.box(
            self,
            Vector3(side * 2.9, -7, 22.15),
            Vector3(2.2, 4.0, 0.3),
            CONCRETE
        )

        # Railway tracks.
        for offset in [-0.72, 0.72]:
            G.box(
                self,
                Vector3(side * 5.9 + offset, -9.98, 42),
                Vector3(0.09, 0.16, 64),
                rail_metal, false
            )

        create_sleepers(side * 5.9, dark)

        # Structural columns.
        for z in [28.0, 38.0, 48.0, 58.0]:
            G.box(
                self,
                Vector3(side * 2.4, -6.95, z),
                Vector3(0.55, 4.1, 0.55),
                CONCRETE
            )

        # Benches.
        for z in [33.0, 53.0]:
            G.box(
                self,
                Vector3(side * 1.65, -8.5, z),
                Vector3(0.55, 0.12, 2.8),
                metal
            )

            for offset in [-1.0, 1.0]:
                G.box(
                    self,
                    Vector3(side * 1.65, -8.8, z + offset),
                    Vector3(0.12, 0.4, 0.12),
                    dark
                )

    # Close platform ends.
    G.box(
        self, Vector3(0, -7, 62),
        Vector3(8, 4, 0.3), CONCRETE
    )

    # Platform lighting.
    for z in [27.0, 37.0, 47.0, 57.0]:
        G.box(
            self,
            Vector3(0, -5.08, z),
            Vector3(5.5, 0.08, 0.20),
            luminous, false
        )

        G.light(
            self,
            Vector3(0, -5.4, z),
            1.5, 8.0
        )

    # Suspended station identification.
    for z in [30.0, 50.0]:
        StationSign.create(
            self, Vector3(0, -5.8, z),
            4.5, 0.6, -5.0,
            "ESTAÇÃO CENTRAL", true
        )

    create_tunnels(CONCRETE)

    if "--disable-static-mesh-batching" not in OS.get_cmdline_user_args():
        var batcher = preload(
            "res://scripts/environment/optimization/static_mesh_batcher.gd"
        )

        var removed: int = batcher.merge_children(self)

        print("[SubwayPlatform] Visuals removed: ", removed)

    if (
        "--disable-subway-region-batching" not in OS.get_cmdline_user_args()
        and "--disable-static-mesh-batching" not in OS.get_cmdline_user_args()
    ):
        batch_regional_structures()

    print("[SubwayPlatform] Platform and tunnels initialized.")


func create_sleepers(x: float, material: Material) -> void:
    var mesh := BoxMesh.new()
    mesh.size = Vector3(2.2, 0.12, 0.22)
    mesh.material = material

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = mesh
    batch.instance_count = 128

    for i in range(128):
        batch.set_instance_transform(
            i,
            Transform3D(
                Basis.IDENTITY,
                Vector3(x, -10.12, 10.25 + i * 0.5)
            )
        )

    var visual := MultiMeshInstance3D.new()
    visual.multimesh = batch
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    add_child(visual)


func create_tunnels(material: Material) -> void:
    for side in [-1.0, 1.0]:
        var x: float = float(side) * 5.9

        for z in [16.0, 68.0]:
            G.box(
                self,
                Vector3(x, -5.3, z),
                Vector3(4.2, 0.4, 12),
                material
            )

            for edge in [-1.0, 1.0]:
                G.box(
                    self,
                    Vector3(x + edge * 2.0, -7.8, z),
                    Vector3(0.3, 5.0, 12),
                    material
                )

        for z in [10.0, 74.0]:
            G.box(
                self,
                Vector3(x, -7.8, z),
                Vector3(4.2, 5.0, 0.3),
                material
            )


func batch_regional_structures() -> void:
    var entries: Array[Dictionary] = []

    for child in get_children():
        if child is MeshInstance3D:
            collect_regional_box(child, entries)

        elif child is StaticBody3D:
            if child.get_script() != null:
                continue

            for item in child.get_children():
                if item is MeshInstance3D:
                    collect_regional_box(item, entries)

    var batcher = preload(
        "res://scripts/environment/optimization/regional_static_batcher.gd"
    )

    batcher.merge_regions(
        self,
        entries,
        12.0,
        "SubwayPlatformRegionBatch"
    )


func collect_regional_box(
    visual: MeshInstance3D,
    entries: Array[Dictionary]
) -> void:
    var box := visual.mesh as BoxMesh

    if box == null:
        return

    # Keep large slabs, rails and long walls independent.
    if maxf(box.size.x, maxf(box.size.y, box.size.z)) > 12.0:
        return

    # Allow only collision children.
    for child in visual.get_children():
        if not child is StaticBody3D:
            return

        if child.get_script() != null:
            return

        for item in child.get_children():
            if not item is CollisionShape3D:
                return

    entries.append({
        "visual": visual
    })
