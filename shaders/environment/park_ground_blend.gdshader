shader_type spatial;

uniform sampler2D vegetation_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D vegetation_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D rock_texture : source_color, filter_linear_mipmap, repeat_enable;

uniform float rock_scale = 16.0;
uniform float rock_threshold = 0.76;

uniform float vegetation_scale = 20.0;
uniform float soil_scale = 13.0;
uniform float soil_threshold = 0.62;
uniform float patch_scale = 0.35;

varying vec3 world_position;

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);

    return mix(
        mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
        mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
        u.y
    );
}

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    float noise_value = value_noise(
        world_position.xz * patch_scale
    );

    float blend = smoothstep(
        soil_threshold - 0.10,
        soil_threshold + 0.10,
        noise_value
    );

    vec3 vegetation = texture(
        vegetation_texture,
        UV * vegetation_scale
    ).rgb;

    vec3 soil = texture(
        soil_texture,
        UV * soil_scale
    ).rgb;

    vec3 vegetation_detail = texture(
        vegetation_normal,
        UV * vegetation_scale
    ).rgb;

    vec2 park_cell = floor(
        (world_position.xz + vec2(18.0)) / 36.0
    );

    float park_random = hash21(
        park_cell + vec2(17.3, 42.8)
    );

    float rock_enabled = step(0.55, park_random);

    float irregular_noise = mix(
        noise_value,
        value_noise(
            world_position.xz * 0.83 + vec2(12.7, 8.3)
        ),
        0.35
    );

    float rock_blend = smoothstep(
        rock_threshold - 0.06,
        rock_threshold + 0.06,
        irregular_noise
    );

    rock_blend *= rock_enabled * mix(
        0.35, 0.75, park_random
    );

    vec3 rock = texture(
        rock_texture,
        UV * rock_scale
    ).rgb;

    vec3 ground_color = mix(vegetation, soil, blend);

    ALBEDO = mix(ground_color, rock, rock_blend);

    NORMAL_MAP = mix(
        vegetation_detail,
        vec3(0.5, 0.5, 1.0),
        max(blend, rock_blend)
    );

    NORMAL_MAP_DEPTH = 0.6;

    ROUGHNESS = 0.95;
    METALLIC = 0.0;
}
