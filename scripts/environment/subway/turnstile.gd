extends RefCounted

const G = preload(
    "res://scripts/environment/subway/subway_geometry.gd"
)

const CardReader = preload(
    "res://scripts/environment/subway/card_reader.gd"
)

const SURFACE = preload(
    "res://assets/shaders/environment/turnstile_surface.gdshader"
)

const METAL_TEXTURE = preload(
    "res://assets/textures/environment/subway_metal/Metal061B_1K-JPG_Color.jpg"
)


static func create(
    parent: Node3D,
    x: float,
    wear: float,
    has_arm: bool
) -> void:
    var gate := Node3D.new()
    gate.name = "Turnstile"
    parent.add_child(gate)
    gate.position = Vector3(x, -4.0, 9.0)

    var material := create_surface(x, wear)

    G.box(
        gate,
        Vector3(0, 0.55, 0),
        Vector3(0.35, 1.1, 0.9),
        material
    )

    CardReader.create(
        gate, Vector3(0, 1.1, -0.2)
    )

    if has_arm:
        var arm := G.box(
            gate,
            Vector3(0.6, 0.825, 0),
            Vector3(0.85, 0.05, 0.05),
            material,
            true
        )

        arm.name = "BlockingArm"


static func create_surface(
    x: float,
    wear: float
) -> ShaderMaterial:
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(x)

    var material := ShaderMaterial.new()
    material.shader = SURFACE

    material.set_shader_parameter(
        "metal_texture", METAL_TEXTURE
    )

    material.set_shader_parameter(
        "wear_strength", wear
    )

    material.set_shader_parameter(
        "wear_offset",
        Vector3(
            rng.randf_range(0, 10),
            rng.randf_range(0, 10),
            rng.randf_range(0, 10)
        )
    )

    return material
