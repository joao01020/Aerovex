extends RefCounted

const G = preload(
    "res://scripts/environment/subway/subway_geometry.gd"
)

const SIGN = preload(
    "res://assets/materials/environment/subway_interior_sign.tres"
)

const METAL = preload(
    "res://assets/materials/environment/subway_metal.tres"
)


static func create(
    parent: Node3D,
    center: Vector3,
    width: float,
    height: float,
    ceiling_height: float,
    title: String,
    double_sided: bool = false
) -> void:
    var sign := Node3D.new()
    sign.name = "StationSign"
    parent.add_child(sign)
    sign.position = center

    # Deterministic surface variation.
    var material := create_sign_material(center, title)

    # Painted sign panel with subtle imperfections.
    G.box(
        sign, Vector3.ZERO,
        Vector3(width, height, 0.12),
        material, false
    )

    # Metallic frame.
    for side in [-1.0, 1.0]:
        G.box(
            sign,
            Vector3(0, side * (height / 2.0 + 0.015), 0),
            Vector3(width + 0.06, 0.03, 0.16),
            METAL, false
        )

        G.box(
            sign,
            Vector3(side * (width / 2.0 + 0.015), 0, 0),
            Vector3(0.03, height, 0.16),
            METAL, false
        )

    # Ceiling suspension rods.
    var sign_top := height / 2.0 + 0.03
    var support_height := ceiling_height - center.y - sign_top

    if support_height > 0.0:
        for side in [-1.0, 1.0]:
            var x: float = float(side) * width * 0.34

            G.box(
                sign,
                Vector3(x, sign_top + support_height / 2.0, 0),
                Vector3(0.045, support_height, 0.045),
                METAL, false
            )

            # Ceiling mounting plate.
            G.box(
                sign,
                Vector3(x, ceiling_height - center.y - 0.015, 0),
                Vector3(0.16, 0.03, 0.16),
                METAL, false
            )

    G.text(
        sign, title,
        Vector3(0, 0, -0.07),
        72, 0.0035, PI
    )

    if double_sided:
        G.text(
            sign, title,
            Vector3(0, 0, 0.07),
            72, 0.0035
        )


static func create_sign_material(
    center: Vector3,
    title: String
) -> ShaderMaterial:
    var rng := RandomNumberGenerator.new()
    rng.seed = hash([center, title])

    var material := SIGN.duplicate() as ShaderMaterial

    var wear := rng.randf_range(0.03, 0.28)
    var brightness := rng.randf_range(0.92, 1.08)

    var paint := Color("#174b76")
    paint.r *= brightness
    paint.g *= brightness
    paint.b *= brightness

    material.set_shader_parameter("paint_color", paint)
    material.set_shader_parameter("wear_strength", wear)

    material.set_shader_parameter(
        "surface_roughness",
        rng.randf_range(0.55, 0.78)
    )

    material.set_shader_parameter(
        "texture_offset",
        Vector2(rng.randf(), rng.randf())
    )

    material.set_shader_parameter(
        "texture_scale",
        rng.randf_range(0.85, 1.35)
    )

    return material
