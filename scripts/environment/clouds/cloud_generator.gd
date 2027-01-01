extends Node3D

const CloudConfig = preload(
    "res://scripts/environment/clouds/cloud_config.gd"
)

const CloudShader = preload(
    "res://assets/shaders/environment/cloud.gdshader"
)

var config := CloudConfig.new()
var rng := RandomNumberGenerator.new()

var cloud_material: ShaderMaterial
var cloud_texture: ImageTexture

var clouds: Array[Dictionary] = []

var atmosphere: WorldEnvironment
var current_density: float = 0.0
var current_color := Color.WHITE

var original_fog_enabled: bool
var original_fog_density: float
var original_fog_color: Color


func _ready() -> void:
    rng.seed = config.seed_value

    atmosphere = get_parent() as WorldEnvironment

    if atmosphere == null or atmosphere.environment == null:
        push_error("[Clouds] Atmosphere unavailable")
        set_process(false)
        return

    original_fog_enabled = atmosphere.environment.fog_enabled
    original_fog_density = atmosphere.environment.fog_density
    original_fog_color = atmosphere.environment.fog_light_color

    cloud_texture = create_cloud_texture()

    cloud_material = ShaderMaterial.new()
    cloud_material.shader = CloudShader

    cloud_material.set_shader_parameter(
        "cloud_texture", cloud_texture
    )

    generate_clouds()

    atmosphere.connect(
        "daylight_changed", update_lighting
    )

    update_lighting(
        float(atmosphere.call("get_daylight"))
    )

    print("[Clouds] Generated: ", clouds.size())


func create_cloud_texture() -> ImageTexture:
    var resolution: int = 128

    var image := Image.create(
        resolution,
        resolution,
        false,
        Image.FORMAT_RGBA8
    )

    var noise := FastNoiseLite.new()
    noise.seed = config.seed_value
    noise.frequency = 0.045
    noise.fractal_octaves = 3

    for y in range(resolution):
        for x in range(resolution):
            var uv := Vector2(
                float(x) / float(resolution - 1),
                float(y) / float(resolution - 1)
            )

            var distance := (
                (uv - Vector2(0.5, 0.5)).length() * 2.0
            )

            var edge := 1.0 - smoothstep(
                0.25, 1.0, distance
            )

            var variation := (
                noise.get_noise_2d(float(x), float(y))
                * 0.5 + 0.5
            )

            var alpha := clampf(
                edge * lerpf(0.35, 1.0, variation),
                0.0,
                1.0
            )

            image.set_pixel(
                x, y, Color(1.0, 1.0, 1.0, alpha)
            )

    image.generate_mipmaps()

    return ImageTexture.create_from_image(image)


func generate_clouds() -> void:
    var altitude := (
        config.base_altitude + config.top_altitude
    ) * 0.5

    var vertical_radius := (
        config.top_altitude - config.base_altitude
    ) * 0.5

    for i in range(config.cloud_count):
        var width := rng.randf_range(
            config.minimum_width,
            config.maximum_width
        )

        var center := Vector3(
            rng.randf_range(
                -config.distribution_radius,
                config.distribution_radius
            ),
            altitude,
            rng.randf_range(
                -config.distribution_radius,
                config.distribution_radius
            )
        )

        var cloud := Node3D.new()
        cloud.name = "Cloud_%02d" % i

        add_child(cloud)
        cloud.position = center

        var radius := Vector3(
            width * 0.5,
            vertical_radius,
            width * 0.4
        )

        create_cloud_particles(cloud, radius)

        clouds.append({
            "node": cloud,
            "radius": radius
        })


func create_cloud_particles(
    cloud: Node3D,
    radius: Vector3
) -> void:
    var mesh := QuadMesh.new()
    mesh.size = Vector2(
        radius.x * 0.9,
        radius.y * 1.2
    )

    mesh.material = cloud_material

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = mesh
    batch.instance_count = config.particles_per_cloud

    for i in range(batch.instance_count):
        var offset := Vector3(
            rng.randf_range(-0.55, 0.55) * radius.x,
            rng.randf_range(-0.4, 0.4) * radius.y,
            rng.randf_range(-0.55, 0.55) * radius.z
        )

        batch.set_instance_transform(
            i,
            Transform3D(Basis.IDENTITY, offset)
        )

    var visual := MultiMeshInstance3D.new()
    visual.name = "CloudParticles"
    visual.multimesh = batch

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    visual.custom_aabb = AABB(
        -radius * 1.5,
        radius * 3.0
    )

    cloud.add_child(visual)


func update_lighting(daylight: float) -> void:
    current_color = Color("#c2cddd").lerp(
        Color("#ffffff"),
        clampf(daylight, 0.0, 1.0)
    )

    cloud_material.set_shader_parameter(
        "cloud_color", current_color
    )


func _process(delta: float) -> void:
    move_clouds(delta)

    if "--disable-cloud-fog" not in OS.get_cmdline_user_args():
        update_cloud_fog(delta)


func move_clouds(delta: float) -> void:
    var movement := (
        config.wind_direction.normalized()
        * config.wind_speed
        * delta
    )

    var limit := config.distribution_radius + 60.0

    for entry in clouds:
        var cloud: Node3D = entry["node"]

        cloud.position += movement

        cloud.position.x = wrapf(
            cloud.position.x, -limit, limit
        )

        cloud.position.z = wrapf(
            cloud.position.z, -limit, limit
        )


func get_cloud_density(location: Vector3) -> float:
    var density: float = 0.0

    for entry in clouds:
        var cloud: Node3D = entry["node"]
        var radius: Vector3 = entry["radius"]

        var relative := (
            location - cloud.global_position
        ) / radius

        var distance := relative.length()

        var local_density := (
            1.0 - smoothstep(0.2, 1.0, distance)
        )

        density = maxf(density, local_density)

    return density


func update_cloud_fog(delta: float) -> void:
    var camera := get_viewport().get_camera_3d()

    var target_density: float = 0.0

    if is_instance_valid(camera):
        target_density = get_cloud_density(
            camera.global_position
        ) * config.maximum_fog_density

    current_density = lerpf(
        current_density,
        target_density,
        1.0 - exp(-delta * 3.0)
    )

    var env := atmosphere.environment

    if current_density < 0.001:
        restore_fog()
        return

    env.fog_enabled = true

    env.fog_density = maxf(
        original_fog_density if original_fog_enabled else 0.0,
        current_density
    )

    env.fog_light_color = current_color


func restore_fog() -> void:
    atmosphere.environment.fog_enabled = original_fog_enabled
    atmosphere.environment.fog_density = original_fog_density
    atmosphere.environment.fog_light_color = original_fog_color


func _exit_tree() -> void:
    if is_instance_valid(atmosphere):
        if atmosphere.environment != null:
            restore_fog()
