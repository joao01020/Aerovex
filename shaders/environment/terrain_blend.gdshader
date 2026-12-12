shader_type spatial;

uniform sampler2D ground_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_texture : source_color, filter_linear_mipmap, repeat_enable;

uniform sampler2D coast_texture : source_color, filter_linear_mipmap, repeat_enable;

uniform float coast_amount : hint_range(0.0, 1.0) = 0.25;
uniform float coast_scale = 15.0;

uniform float rock_amount : hint_range(0.0, 1.0) = 0.35;
uniform float patch_size = 32.0;

varying vec3 terrain_position;
varying float terrain_slope;

float hash_value(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
    vec2 cell = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);

    return mix(
        mix(hash_value(cell), hash_value(cell + vec2(1.0, 0.0)), u.x),
        mix(hash_value(cell + vec2(0.0, 1.0)),
            hash_value(cell + vec2(1.0, 1.0)), u.x),
        u.y
    );
}

void vertex() {
    terrain_position = VERTEX;
    terrain_slope = 1.0 - abs(NORMAL.y);
}

void fragment() {
    vec2 position = terrain_position.xz;

    float distribution = value_noise(position / patch_size);

    float mountain_mask = smoothstep(
        90.0,
        140.0,
        max(abs(position.x), abs(position.y))
    );

    float threshold = 1.0 - rock_amount;

    float blend = smoothstep(
        threshold - 0.12,
        threshold + 0.12,
        distribution + terrain_slope * 0.6
    ) * mountain_mask;

    vec3 ground = texture(ground_texture, UV).rgb;
    vec3 rock = texture(rock_texture, UV).rgb;

    float coast_distribution = value_noise(
        position / 18.0 + vec2(37.0, 19.0)
    );

    float elevation = smoothstep(
        5.0, 25.0, terrain_position.y
    );

    float coast_threshold = 1.0 - coast_amount;

    float coast_blend = smoothstep(
        coast_threshold - 0.10,
        coast_threshold + 0.10,
        coast_distribution
            + terrain_slope * 0.6
            + elevation * 0.08
    ) * mountain_mask;

    vec3 coast = texture(
        coast_texture,
        position / coast_scale
    ).rgb;

    vec3 mixed_ground = mix(ground, rock, blend);

    ALBEDO = mix(mixed_ground, coast, coast_blend);
    ROUGHNESS = 0.95;
    METALLIC = 0.0;
}
