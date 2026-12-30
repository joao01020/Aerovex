shader_type spatial;

uniform sampler2D base_texture :
    source_color, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D normal_texture :
    hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D roughness_texture :
    filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D dirt_texture :
    filter_linear_mipmap, repeat_enable;

uniform vec2 base_uv_scale = vec2(86.0);
uniform float dirt_strength : hint_range(0.0, 1.0) = 0.35;
uniform float stain_strength : hint_range(0.0, 1.0) = 0.45;

varying vec3 world_position;

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 base_uv = UV * base_uv_scale;
    vec2 position = world_position.xz;

    vec3 base_color = texture(
        base_texture, base_uv
    ).rgb;

    float fine_dirt = texture(
        dirt_texture,
        position / 4.7
    ).r;

    float regional_dirt = texture(
        dirt_texture,
        position / 23.7 + vec2(0.37, 0.81)
    ).r;

    float dirt = smoothstep(
        0.08, 0.45,
        fine_dirt * regional_dirt
    ) * dirt_strength;

    float stains = smoothstep(
        0.38, 0.72,
        fine_dirt * 0.65 + regional_dirt * 0.35
    ) * stain_strength;

    vec3 dusty_color = mix(
        base_color,
        mix(base_color, vec3(0.24, 0.20, 0.16), 0.65),
        dirt
    );

    ALBEDO = mix(
        dusty_color,
        dusty_color * vec3(0.35, 0.38, 0.40),
        stains
    );

    NORMAL_MAP = texture(normal_texture, base_uv).rgb;
    NORMAL_MAP_DEPTH = 0.7;

    ROUGHNESS = mix(
        texture(roughness_texture, base_uv).g,
        0.98,
        dirt
    );

    METALLIC = 0.0;
}
