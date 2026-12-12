shader_type spatial;

uniform sampler2D wear_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 paint_color : source_color = vec4(0.09, 0.29, 0.46, 1.0);
uniform float wear_strength : hint_range(0.0, 1.0) = 0.12;
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.65;
uniform vec2 texture_offset = vec2(0.0);
uniform float texture_scale = 1.0;

void fragment() {
    vec2 wear_uv = UV * texture_scale + texture_offset;

    vec3 wear = texture(wear_texture, wear_uv).rgb;

    float detail = dot(wear, vec3(0.299, 0.587, 0.114));
    float imperfections = smoothstep(0.35, 0.85, detail);

    vec3 painted_surface = paint_color.rgb;
    vec3 worn_surface = mix(
        painted_surface,
        vec3(detail),
        0.45
    );

    ALBEDO = mix(
        painted_surface,
        worn_surface,
        imperfections * wear_strength
    );

    METALLIC = 0.15;

    ROUGHNESS = clamp(
        surface_roughness + (detail - 0.5) * wear_strength,
        0.35,
        0.95
    );
}
