shader_type spatial;

render_mode specular_disabled;

void fragment() {
    ALBEDO = vec3(0.085, 0.085, 0.090);
    ROUGHNESS = 1.0;
    METALLIC = 0.0;
}
