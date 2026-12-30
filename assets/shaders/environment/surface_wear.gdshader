shader_type spatial;

uniform sampler2D base_texture :
    source_color, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D normal_texture :
    hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D roughness_texture :
    filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D wear_color_texture :
    source_color, filter_linear_mipmap, repeat_enable;

uniform sampler2D wear_opacity_texture :
    filter_linear_mipmap, repeat_enable;

uniform vec2 base_uv_scale = vec2(33.6, 22.4);
uniform float wear_texture_size = 6.0;
uniform float wear_strength : hint_range(0.0, 1.0) = 0.25;
uniform float normal_strength = 0.8;
uniform vec3 aging_tint = vec3(0.48, 0.42, 0.34);

varying vec3 world_position;

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 base_uv = UV * base_uv_scale;
    vec2 wear_uv = world_position.xz / wear_texture_size;

    vec3 base_color = texture(base_texture, base_uv).rgb;

    vec3 wear_color = texture(
        wear_color_texture, wear_uv
    ).rgb;

    float wear_mask = texture(
        wear_opacity_texture, wear_uv
    ).r;

    float variation = 0.85 + 0.15 * sin(
        world_position.x * 0.17 +
        world_position.z * 0.11
    );

    float wear = clamp(
        wear_mask * wear_strength * variation,
        0.0, 1.0
    );

    float accumulated_dirt = smoothstep(
        0.15, 0.65, wear_mask
    );

    float patches = smoothstep(
        0.15, 0.75,
        sin(world_position.x * 0.71) *
        cos(world_position.z * 0.53) * 0.5 + 0.5
    );

    float aging = clamp(
        accumulated_dirt * 0.65 + patches * 0.45,
        0.0, 1.0
    );

    vec3 aged_color = mix(
        base_color,
        base_color * aging_tint,
        aging
    );

    ALBEDO = mix(aged_color, wear_color, wear);

    NORMAL_MAP = texture(normal_texture, base_uv).rgb;
    NORMAL_MAP_DEPTH = normal_strength;

    ROUGHNESS = mix(
        texture(roughness_texture, base_uv).g,
        0.95,
        wear
    );

    METALLIC = 0.0;
}
