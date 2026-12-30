extends Node3D

const Geometry = preload(
    "res://scripts/environment/subway/subway_geometry.gd"
)

const FLOOR = preload(
    "res://assets/materials/environment/subway_floor.tres"
)

const WALL = preload(
    "res://assets/materials/environment/interior_wall.tres"
)

const CONCRETE = preload(
    "res://assets/materials/environment/building_concrete.tres"
)


const METAL = preload(
    "res://assets/materials/environment/subway_metal.tres"
)

const CEILING = preload(
    "res://assets/materials/environment/subway_ceiling.tres"
)


const Turnstile = preload(
    "res://scripts/environment/subway/turnstile.gd"
)


const StationSign = preload(
    "res://scripts/environment/subway/station_sign.gd"
)


func _ready() -> void:
    var metal := METAL
    var dark := Geometry.material("#303940")
    var screen := Geometry.material("#77c5e3", true)
    var luminous := Geometry.material("#e3edff", true)

    # Floor and ceiling.
    Geometry.box(
        self, Vector3(0, -4.15, 7),
        Vector3(12, 0.3, 10), FLOOR
    )

    Geometry.box(
        self, Vector3(0, -0.45, 7),
        Vector3(12, 0.3, 10), CEILING
    )

    # Side walls.
    for side in [-1.0, 1.0]:
        Geometry.box(
            self, Vector3(side * 6, -2.3, 7),
            Vector3(0.3, 3.4, 10), WALL
        )

        Geometry.box(
            self, Vector3(side * 3.9, -2.3, 2.15),
            Vector3(4.2, 3.4, 0.3), WALL
        )

        Geometry.box(
            self, Vector3(side * 3.9, -2.3, 11.85),
            Vector3(4.2, 3.4, 0.3), WALL
        )

    # Double-sided ticket machines.
    for i in range(3):
        var x := -4.5 + float(i) * 1.25

        Geometry.box(
            self, Vector3(x, -3.05, 4),
            Vector3(0.85, 1.9, 0.55), metal
        )

        for side in [-1.0, 1.0]:
            Geometry.box(
                self,
                Vector3(x, -2.65, 4 + side * 0.29),
                Vector3(0.62, 0.52, 0.03),
                dark, false
            )

            Geometry.box(
                self,
                Vector3(x, -2.65, 4 + side * 0.32),
                Vector3(0.52, 0.39, 0.02),
                screen, false
            )

            Geometry.box(
                self,
                Vector3(x, -3.35, 4 + side * 0.30),
                Vector3(0.42, 0.08, 0.04),
                dark, false
            )

            Geometry.text(
                self, "BILHETES",
                Vector3(x, -2.65, 4 + side * 0.337),
                32, 0.0015,
                PI if side < 0 else 0.0
            )

    # Ticket counter.
    Geometry.box(
        self, Vector3(4.2, -3.45, 4),
        Vector3(2.6, 1.1, 1.2), dark
    )

    Geometry.box(
        self, Vector3(4.2, -2.85, 4),
        Vector3(2.8, 0.12, 1.4), metal
    )

    # Turnstiles with deterministic wear distribution.
    var wear_levels: Array[float] = [
        0.0, 0.15, 0.35, 0.50, 0.80
    ]

    var rng := RandomNumberGenerator.new()
    rng.seed = 71943

    for i in range(wear_levels.size() - 1, 0, -1):
        var j := rng.randi_range(0, i)
        var temporary := wear_levels[i]
        wear_levels[i] = wear_levels[j]
        wear_levels[j] = temporary

    for i in range(5):
        var x := -2.4 + float(i) * 1.2

        Turnstile.create(
            self,
            x,
            wear_levels[i],
            i < 4
        )

    # Turnstile side barriers.
    var barrier_glass := StandardMaterial3D.new()
    barrier_glass.albedo_color = Color(0.45, 0.65, 0.75, 0.25)
    barrier_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    barrier_glass.roughness = 0.2

    for side in [-1.0, 1.0]:
        Geometry.box(
            self,
            Vector3(side * 4.225, -3.92, 9),
            Vector3(3.25, 0.16, 0.18),
            metal
        )

        Geometry.box(
            self,
            Vector3(side * 4.225, -3.35, 9),
            Vector3(3.25, 0.98, 0.06),
            barrier_glass
        )

        Geometry.box(
            self,
            Vector3(side * 4.225, -2.82, 9),
            Vector3(3.25, 0.08, 0.12),
            metal
        )

        for x in [2.65, 4.225, 5.8]:
            Geometry.box(
                self,
                Vector3(side * x, -3.35, 9),
                Vector3(0.08, 1.3, 0.12),
                metal
            )

    # Ceiling lights.
    for z in [4.5, 9.5]:
        Geometry.box(
            self, Vector3(0, -0.65, z),
            Vector3(8, 0.08, 0.18), luminous, false
        )

        Geometry.light(
            self, Vector3(0, -0.9, z),
            1.4, 8.0
        )

    # Suspended directional signs.
    StationSign.create(
        self, Vector3(0, -1.2, 4),
        3.6, 0.45, -0.6,
        "BILHETERIA"
    )

    StationSign.create(
        self, Vector3(0, -1.2, 10.5),
        3.6, 0.45, -0.6,
        "PLATAFORMA"
    )

    if "--disable-static-mesh-batching" not in OS.get_cmdline_user_args():
        var batcher = preload(
            "res://scripts/environment/optimization/static_mesh_batcher.gd"
        )

        var removed: int = batcher.merge_children(self)

        print("[TicketHall] Visuals removed: ", removed)

    if (
        "--disable-subway-region-batching" not in OS.get_cmdline_user_args()
        and "--disable-static-mesh-batching" not in OS.get_cmdline_user_args()
    ):
        batch_regional_structures()

    print("[TicketHall] Ticket hall initialized.")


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
        "TicketHallRegionBatch"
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
