shader_type spatial;

render_mode cull_disabled, specular_disabled;

uniform vec3 root_color : source_color = vec3(
    0.165, 0.239, 0.078
);

uniform vec3 tip_color : source_color = vec3(
    0.380, 0.478, 0.161
);

uniform float wind_strength = 0.015;
uniform float wind_speed = 1.5;

void vertex() {
    float phase = dot(
        MODEL_MATRIX[3].xz,
        vec2(0.63, 0.91)
    );

    float height = UV.y * UV.y;

    float camera_distance = distance(
        CAMERA_POSITION_WORLD,
        MODEL_MATRIX[3].xyz
    );

    float fade = 1.0 - smoothstep(
        12.0,
        18.0,
        camera_distance
    );

    VERTEX.x += sin(
        TIME * wind_speed + phase
    ) * wind_strength * height;

    VERTEX.z += cos(
        TIME * 1.1 + phase
    ) * 0.009 * height;

    VERTEX *= fade;
}

void fragment() {
    float gradient = smoothstep(
        0.0,
        1.0,
        UV.y
    );

    ALBEDO = mix(
        root_color,
        tip_color,
        gradient
    ) * COLOR.rgb;

    ROUGHNESS = 0.95;
    METALLIC = 0.0;
}
