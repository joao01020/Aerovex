extends Node3D

var water_visual: MeshInstance3D
var water_material: ShaderMaterial

var lod_enabled := false
var optimization_enabled := false

var current_lod := -1

const LOD_NEAR := 100.0
const LOD_MEDIUM := 300.0
const LOD_FAR := 650.0
const LOD_HYSTERESIS := 25.0

const Layout = preload(
    "res://scripts/environment/expansion/expansion_lake_layout.gd"
)


func _ready() -> void:
    if not Layout.enabled():
        queue_free()
        return

    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    lod_enabled = (
        "--preview-lake-lod"
        in OS.get_cmdline_user_args()
        and "--preview-lake-water-v3"
        in OS.get_cmdline_user_args()
    )

    optimization_enabled = (
        "--preview-lake-shader-optimization"
        in OS.get_cmdline_user_args()
        and "--preview-lake-water-v3"
        in OS.get_cmdline_user_args()
    )

    var segments := 64

    for i in range(segments):
        var a := TAU * float(i) / float(segments)
        var b := TAU * float(i + 1) / float(segments)

        var p1 := shoreline(a)
        var p2 := shoreline(b)

        if optimization_enabled:
            var inner1 := p1 * 0.78
            var inner2 := p2 * 0.78

            add_water_vertex(surface, Vector2.ZERO, 0.0)
            add_water_vertex(surface, inner1, 0.0)
            add_water_vertex(surface, inner2, 0.0)

            add_water_vertex(surface, inner1, 0.0)
            add_water_vertex(surface, p1, 1.0)
            add_water_vertex(surface, p2, 1.0)

            add_water_vertex(surface, inner1, 0.0)
            add_water_vertex(surface, p2, 1.0)
            add_water_vertex(surface, inner2, 0.0)
        else:
            add_water_vertex(surface, Vector2.ZERO)
            add_water_vertex(surface, p1)
            add_water_vertex(surface, p2)

    surface.generate_normals()

    var water := MeshInstance3D.new()
    water.name = "WaterSurface"
    water.mesh = surface.commit()

    var material := ShaderMaterial.new()
    material.shader = preload(
        "res://shaders/environment/expansion_water.gdshader"
    )

    if "--preview-lake-water-v2" in OS.get_cmdline_user_args():
        material.shader = preload(
            "res://shaders/environment/expansion_water_v2.gdshader"
        )

        material.set_shader_parameter(
            "lake_radius",
            Layout.RADIUS
        )

        print("[ExpansionLake] Water V2 enabled")

    if "--preview-lake-water-v3" in OS.get_cmdline_user_args():
        material.shader = preload(
            "res://shaders/environment/expansion_water_v3.gdshader"
        )

        material.set_shader_parameter(
            "lake_radius",
            Layout.RADIUS
        )

        print("[ExpansionLake] Water V3 enabled")

    if "--preview-lake-water-v3" in OS.get_cmdline_user_args():
        var glints_enabled := (
            "--preview-lake-glints"
            in OS.get_cmdline_user_args()
        )

        material.set_shader_parameter(
            "glints_enabled",
            glints_enabled
        )

        print(
            "[ExpansionLake] Directional glints: ",
            glints_enabled
        )

    if "--preview-lake-water-v3" in OS.get_cmdline_user_args():
        material.set_shader_parameter(
            "shader_optimization",
            optimization_enabled
        )

    water_visual = water
    water_material = material

    water.material_override = material

    water.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    water.position = Vector3(
        Layout.CENTER.x,
        Layout.WATER_LEVEL + 0.025,
        Layout.CENTER.y
    )

    add_child(water)

    print("[ExpansionLake] Water initialized")
    print(
        "[ExpansionLake] Surface triangles: ",
        segments * (3 if optimization_enabled else 1)
    )

    print("[LakeLOD] Enabled: ", lod_enabled)
    print("[LakeShader] Optimized: ", optimization_enabled)
    print("[ExpansionLake] Real-time reflections: disabled")
    print("[ExpansionLake] Physics simulation: disabled")


func shoreline(angle: float) -> Vector2:
    var variation := (
        sin(angle * 3.0) * 0.07
        + cos(angle * 5.0) * 0.04
        + sin(angle * 7.0) * 0.025
    )

    return Vector2(
        cos(angle) * Layout.RADIUS.x,
        sin(angle) * Layout.RADIUS.y
    ) * (1.0 + variation) * 0.99


func add_water_vertex(
    surface: SurfaceTool,
    point: Vector2,
    shallow: float = 0.0
) -> void:
    surface.set_color(
        Color(shallow, shallow, shallow, 1.0)
    )

    surface.set_uv(point / 20.0)

    surface.add_vertex(
        Vector3(point.x, 0.0, point.y)
    )


func update_water_lod() -> void:
    if not lod_enabled:
        return

    if not is_instance_valid(water_visual):
        return

    var camera := get_viewport().get_camera_3d()

    if camera == null:
        return

    var local := water_visual.to_local(
        camera.global_position
    )

    var bounds := water_visual.mesh.get_aabb()
    var nearest := Vector3(
        clampf(local.x, bounds.position.x, bounds.end.x),
        0.0,
        clampf(local.z, bounds.position.z, bounds.end.z)
    )

    var distance := local.distance_to(nearest)

    var target := current_lod

    if current_lod < 0:
        if distance <= LOD_NEAR:
            target = 0
        elif distance <= LOD_MEDIUM:
            target = 1
        elif distance <= LOD_FAR:
            target = 2
        else:
            target = 3
    else:
        match current_lod:
            0:
                if distance > LOD_NEAR + LOD_HYSTERESIS:
                    target = 1
            1:
                if distance < LOD_NEAR - LOD_HYSTERESIS:
                    target = 0
                elif distance > LOD_MEDIUM + LOD_HYSTERESIS:
                    target = 2
            2:
                if distance < LOD_MEDIUM - LOD_HYSTERESIS:
                    target = 1
                elif distance > LOD_FAR + LOD_HYSTERESIS:
                    target = 3
            3:
                if distance < LOD_FAR - LOD_HYSTERESIS:
                    target = 2

    if target == current_lod:
        return

    current_lod = target

    water_visual.visible = current_lod < 3

    water_material.set_shader_parameter(
        "water_quality",
        mini(current_lod, 2)
    )

    if "--profile-lake" in OS.get_cmdline_user_args():
        print(
            "[LakeLOD] Level: ", current_lod,
            " | Distance: ", snappedf(distance, 0.1),
            " | Visible: ", water_visual.visible
        )
