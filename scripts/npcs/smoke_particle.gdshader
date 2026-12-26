shader_type spatial;

render_mode unshaded, blend_mix,
    depth_draw_never, cull_disabled,
    fog_disabled;

void vertex() {
    vec3 particle_scale = vec3(
        length(MODEL_MATRIX[0].xyz),
        length(MODEL_MATRIX[1].xyz),
        length(MODEL_MATRIX[2].xyz)
    );

    MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
        vec4(INV_VIEW_MATRIX[0].xyz * particle_scale.x, 0.0),
        vec4(INV_VIEW_MATRIX[1].xyz * particle_scale.y, 0.0),
        vec4(INV_VIEW_MATRIX[2].xyz * particle_scale.z, 0.0),
        MODEL_MATRIX[3]
    );
}

void fragment() {
    vec2 p = UV * 2.0 - 1.0;

    float distortion =
        sin(p.x * 9.0 + p.y * 5.0) * 0.06;

    float radius = length(p) + distortion;

    float density = 1.0 - smoothstep(
        0.0, 1.0, radius
    );

    ALBEDO = vec3(0.72, 0.74, 0.77);
    ALPHA = density * density * COLOR.a * 0.7;
}
