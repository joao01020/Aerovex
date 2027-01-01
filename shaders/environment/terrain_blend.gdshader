shader_type spatial;

uniform sampler2D ground_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_texture : source_color, filter_linear_mipmap, repeat_enable;

uniform sampler2D coast_texture : source_color, filter_linear_mipmap, repeat_enable;

uniform float coast_amount : hint_range(0.0, 1.0) = 0.25;
uniform float coast_scale = 15.0;

uniform float rock_amount : hint_range(0.0, 1.0) = 0.35;
uniform sampler2D distribution_texture : filter_linear, repeat_disable;
uniform float distribution_world_size = 1000.0;

uniform float residential_lawn_strength
    : hint_range(0.0, 1.0) = 0.0;

uniform vec4 residential_lawn_color
    : source_color = vec4(0.30, 0.34, 0.21, 1.0);

varying vec3 terrain_position;
varying float terrain_slope;

void vertex() {
    terrain_position = VERTEX;
    terrain_slope = 1.0 - abs(NORMAL.y);
}

void fragment() {
    vec2 position = terrain_position.xz;

    vec2 distribution_uv = position / distribution_world_size + vec2(0.5);
    vec2 distribution_sample = texture(
        distribution_texture,
        distribution_uv
    ).rg;

    float distribution = distribution_sample.r;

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

    float coast_distribution = distribution_sample.g;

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

    vec3 final_ground = mix(
        mixed_ground, coast, coast_blend
    );

    if (
        residential_lawn_strength > 0.0
        && position.x > 22.0
        && position.x < 86.0
        && position.y > -50.0
        && position.y < 50.0
    ) {
        float residential_mask =
            smoothstep(22.0, 36.0, position.x)
            * (1.0 - smoothstep(72.0, 86.0, position.x))
            * smoothstep(-50.0, -32.0, position.y)
            * (1.0 - smoothstep(32.0, 50.0, position.y));

        float detail = dot(
            ground,
            vec3(0.299, 0.587, 0.114)
        );

        float soft_variation = mix(
            0.82,
            1.12,
            clamp(detail * 2.0, 0.0, 1.0)
        );

        float natural_distribution = mix(
            0.70,
            1.0,
            smoothstep(
                0.10,
                0.90,
                distribution_sample.r
            )
        );

        vec3 lawn_tint =
            residential_lawn_color.rgb * soft_variation;

        vec3 lawn = mix(
            ground,
            lawn_tint,
            0.55
        );

        residential_mask *= natural_distribution;

        final_ground = mix(
            final_ground,
            lawn,
            residential_mask * residential_lawn_strength
        );
    }

    ALBEDO = final_ground;
    ROUGHNESS = 0.95;
    METALLIC = 0.0;
}
