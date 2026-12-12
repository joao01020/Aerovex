shader_type spatial;

uniform sampler2D metal_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

uniform float wear_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 wear_offset = vec3(0.0);

varying vec3 local_position;
varying vec3 local_normal;

float hash_value(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
    local_position = VERTEX;
    local_normal = NORMAL;
}

void fragment() {
    vec3 p = local_position + wear_offset;
    vec3 n = abs(normalize(local_normal));

    vec2 uv;

    if (n.x > n.y && n.x > n.z) {
        uv = p.zy;
    } else if (n.y > n.z) {
        uv = p.xz;
    } else {
        uv = p.xy;
    }

    vec3 metal = texture(metal_texture, uv * 1.5).rgb;

    vec2 scratch_uv = uv * vec2(110.0, 7.0);
    vec2 cell = floor(scratch_uv);
    vec2 f = fract(scratch_uv);

    float random_value = hash_value(cell);
    float scratch = 1.0 - smoothstep(0.015, 0.08, abs(f.x - 0.5));

    scratch *= smoothstep(0.08, 0.25, f.y);
    scratch *= 1.0 - smoothstep(0.65, 0.95, f.y);
    scratch *= step(1.0 - wear_strength * 0.5, random_value);

    float stain = smoothstep(
        0.25, 0.75,
        dot(metal, vec3(0.299, 0.587, 0.114))
    );

    vec3 clean_surface = mix(vec3(0.48), metal, 0.35);

    vec3 worn_surface = mix(
        clean_surface,
        metal * 0.75,
        stain * wear_strength * 0.65
    );

    ALBEDO = mix(
        worn_surface,
        vec3(0.68),
        scratch * wear_strength * 0.65
    );

    METALLIC = 0.45;

    ROUGHNESS = clamp(
        0.48 + stain * wear_strength * 0.35,
        0.35, 0.95
    );
}
