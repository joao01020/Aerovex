extends RefCounted

const MapStyle = preload(
    "res://scripts/navigation/map_style.gd"
)


const TEXTURE_SIZE := 1024

const GRASS_COLOR := MapStyle.TERRAIN
const HILL_COLOR := MapStyle.HILLS
const ROCK_COLOR := MapStyle.ROCK
const CONTOUR_COLOR := MapStyle.CONTOUR

var texture: ImageTexture
var bounds := Rect2()


func generate(terrain: Node3D, startup_tree: SceneTree = null) -> void:
    var visual := terrain.get_node_or_null("TerrainMesh") as MeshInstance3D

    if visual == null or visual.mesh == null:
        return

    var arrays := visual.mesh.surface_get_arrays(0)
    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]

    var resolution: int = terrain.get("resolution")
    var terrain_size: float = terrain.get("terrain_size")
    var stride := resolution + 1

    var half := terrain_size * 0.5
    var step := terrain_size / float(resolution)

    var heights := PackedFloat32Array()
    heights.resize(stride * stride)
    heights.fill(NAN)

    var populated := 0

    var slice_started := Time.get_ticks_usec()
    var vertex_index := 0
    for vertex in vertices:
        if startup_tree != null:
            if vertex_index % 256 == 0 and Time.get_ticks_usec() - slice_started >= 6000:
                await startup_tree.process_frame
                slice_started = Time.get_ticks_usec()
            vertex_index += 1
        var ix := clampi(
            roundi((vertex.x + half) / step),
            0, resolution
        )

        var iz := clampi(
            roundi((vertex.z + half) / step),
            0, resolution
        )

        var index := iz * stride + ix

        if is_nan(heights[index]):
            populated += 1

        heights[index] = vertex.y

    for iz in range(stride):
        if startup_tree != null and Time.get_ticks_usec() - slice_started >= 6000:
            await startup_tree.process_frame
            slice_started = Time.get_ticks_usec()
        for ix in range(stride):
            var index := iz * stride + ix

            if is_nan(heights[index]):
                heights[index] = float(
                    terrain.call(
                        "get_height",
                        -half + float(ix) * step,
                        -half + float(iz) * step
                    )
                )

    print(
        "[TerrainMap] Recovered grid samples: ",
        populated, "/", heights.size()
    )

    bounds = Rect2(
        Vector2(-half, -half),
        Vector2.ONE * terrain_size
    )

    var image := Image.create(
        TEXTURE_SIZE,
        TEXTURE_SIZE,
        false,
        Image.FORMAT_RGBA8
    )

    slice_started = Time.get_ticks_usec()
    for z in range(TEXTURE_SIZE):
        if startup_tree != null and Time.get_ticks_usec() - slice_started >= 6000:
            await startup_tree.process_frame
            slice_started = Time.get_ticks_usec()
        for x in range(TEXTURE_SIZE):
            var gx := float(x) / float(TEXTURE_SIZE - 1) * resolution
            var gz := float(z) / float(TEXTURE_SIZE - 1) * resolution

            var ix := mini(floori(gx), resolution - 1)
            var iz := mini(floori(gz), resolution - 1)

            var fx := gx - ix
            var fz := gz - iz

            var a := heights[iz * stride + ix]
            var b := heights[iz * stride + ix + 1]
            var c := heights[(iz + 1) * stride + ix]
            var d := heights[(iz + 1) * stride + ix + 1]

            var height := lerpf(
                lerpf(a, b, fx),
                lerpf(c, d, fx),
                fz
            )

            var color := get_height_color(height)

            var slope_x := lerpf(b - a, d - c, fz) / step
            var slope_z := lerpf(c - a, d - b, fx) / step

            var normal := Vector3(
                -slope_x, 1.0, -slope_z
            ).normalized()

            var light_direction := Vector3(
                -0.65, 0.75, -0.45
            ).normalized()

            var illumination := normal.dot(light_direction)
            var shade := clampf(
                1.0 + (illumination - light_direction.y) * 0.65,
                0.65,
                1.30
            )

            color = Color(
                clampf(color.r * shade, 0.0, 1.0),
                clampf(color.g * shade, 0.0, 1.0),
                clampf(color.b * shade, 0.0, 1.0),
                1.0
            )

            if height > 5.0:
                var contour := fposmod(height, 5.0)

                if contour < 0.20:
                    color = color.lerp(CONTOUR_COLOR, 0.45)

            image.set_pixel(x, z, color)

    texture = ImageTexture.create_from_image(image)

    print("[TerrainMap] Topographic texture generated.")


func get_height_color(height: float) -> Color:
    if height < 15.0:
        return GRASS_COLOR.lerp(
            HILL_COLOR,
            clampf(height / 15.0, 0.0, 1.0)
        )

    return HILL_COLOR.lerp(
        ROCK_COLOR,
        clampf((height - 15.0) / 25.0, 0.0, 1.0)
    )
