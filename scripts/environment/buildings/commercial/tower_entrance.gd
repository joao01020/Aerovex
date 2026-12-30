extends RefCounted

const G = preload(
    "res://scripts/environment/subway/subway_geometry.gd"
)

const METAL = preload(
    "res://assets/materials/environment/subway_metal.tres"
)

const GRANITE = preload(
    "res://assets/materials/environment/subway_floor.tres"
)

const SURFACE = preload(
    "res://assets/shaders/environment/turnstile_surface.gdshader"
)

const METAL_TEXTURE = preload(
    "res://assets/textures/environment/subway_metal/Metal061B_1K-JPG_Color.jpg"
)

static var glass := G.material("#263d49")
static var rubber := G.material("#171c20")
static var indicator := G.material("#54d99a", true)


static func create(
    parent: Node3D,
    origin: Vector3,
    width: float
) -> void:
    var root := Node3D.new()
    root.name = "TowerEntrance"
    parent.add_child(root)

    root.position = origin + Vector3(
        0, 0, -width * 0.5 - 0.15
    )

    var surface := create_surface(origin)

    # Reinforced double doors.
    for side in [-1.0, 1.0]:
        var x: float = float(side) * 0.47

        G.box(
            root, Vector3(x, 1.5, 0),
            Vector3(0.92, 2.5, 0.09),
            surface, false
        )

        # Narrow vertical window.
        G.box(
            root, Vector3(x, 1.95, -0.052),
            Vector3(0.34, 1.12, 0.025),
            rubber, false
        )

        G.box(
            root, Vector3(x, 1.95, -0.068),
            Vector3(0.28, 1.06, 0.012),
            glass, false
        )

        # Pull handle.
        var handle_x: float = float(side) * 0.17

        G.box(
            root, Vector3(handle_x, 1.35, -0.15),
            Vector3(0.045, 0.48, 0.045),
            METAL, false
        )

        for y in [1.15, 1.55]:
            G.box(
                root, Vector3(handle_x, y, -0.095),
                Vector3(0.045, 0.045, 0.11),
                METAL, false
            )

        # Lower protective kick plate.
        G.box(
            root, Vector3(x, 0.39, -0.052),
            Vector3(0.84, 0.22, 0.02),
            METAL, false
        )

    # Central seal.
    G.box(
        root, Vector3(0, 1.5, -0.025),
        Vector3(0.018, 2.5, 0.08),
        rubber, false
    )

    # Reinforced outer frame.
    for side in [-1.0, 1.0]:
        G.box(
            root,
            Vector3(side * 0.98, 1.5, -0.025),
            Vector3(0.10, 2.6, 0.15),
            METAL, false
        )

    G.box(
        root, Vector3(0, 2.8, -0.025),
        Vector3(2.06, 0.10, 0.15),
        METAL, false
    )

    # Granite threshold.
    G.box(
        root, Vector3(0, 0.23, -0.12),
        Vector3(2.1, 0.06, 0.40),
        GRANITE, false
    )

    # Electronic access panel.
    G.box(
        root, Vector3(1.18, 1.35, 0),
        Vector3(0.13, 0.22, 0.08),
        rubber, false
    )

    G.box(
        root, Vector3(1.18, 1.42, -0.043),
        Vector3(0.065, 0.012, 0.006),
        indicator, false
    )


    var args := OS.get_cmdline_user_args()

    if (
        "--disable-entrance-metal-batching" not in args
        and "--disable-commercial-batching" not in args
    ):
        var batcher = preload(
            "res://scripts/environment/optimization/static_mesh_batcher.gd"
        )

        var removed: int = batcher.merge_children(root, true)

        if removed > 0:
            print(
                "[EntranceMetalBatch] Tower | Removed: ",
                removed
            )


static func create_surface(
    origin: Vector3
) -> ShaderMaterial:
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(origin)

    var material := ShaderMaterial.new()
    material.shader = SURFACE

    material.set_shader_parameter(
        "metal_texture", METAL_TEXTURE
    )

    material.set_shader_parameter(
        "wear_strength",
        rng.randf_range(0.08, 0.65)
    )

    material.set_shader_parameter(
        "wear_offset",
        Vector3(
            rng.randf_range(0, 20),
            rng.randf_range(0, 20),
            rng.randf_range(0, 20)
        )
    )

    return material
