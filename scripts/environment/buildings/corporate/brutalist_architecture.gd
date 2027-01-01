extends RefCounted

const WIDTH := 12.0
const DEPTH := 12.0
const FLOORS := 5
const FLOOR_HEIGHT := 3.6
const HEIGHT := FLOORS * FLOOR_HEIGHT

# Main entrance faces the positive Z street.
const CORP_FRONT_SIDE := 1.0

var root: Node3D
var body: StaticBody3D
var surface := SurfaceTool.new()
var pieces := 0


func generate(parent: Node3D) -> void:
    root = Node3D.new()
    root.name = "CorpBrutalistStructure"
    parent.add_child(root)

    body = StaticBody3D.new()
    body.name = "StructuralPhysics"
    root.add_child(body)

    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    create_slabs()
    create_columns()
    create_sculptural_columns()
    create_roof()

    var material := preload(
        "res://assets/materials/environment/corp_concrete_shared.tres"
    )

    surface.set_material(material)

    var visual := MeshInstance3D.new()
    visual.name = "ConcreteStructure"
    visual.mesh = surface.commit()
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(visual)

    create_closed_facade()

    print("[CorpStructure] Structural pieces: ", pieces)
    print("[CorpStructure] Triangles: ", pieces * 12)
    print("[CorpStructure] Visual batches: 1")
    print("[CorpConcreteV1] Textured concrete | Static UVs")
    print("[CorpStructure] Static bodies: 1")
    print("[CorpStructure] Collision shapes: ", pieces)


func create_slabs() -> void:
    for level in range(FLOORS + 1):
        add_piece(
            Vector3(0, level * FLOOR_HEIGHT + 0.12, 0),
            Vector3(WIDTH, 0.24, DEPTH)
        )


func create_columns() -> void:
    for x in [-5.5, 5.5]:
        for z in [-5.5, -1.8, 1.8, 5.5]:
            add_piece(
                Vector3(x, HEIGHT * 0.5, z),
                Vector3(0.45, HEIGHT, 0.45)
            )


func create_sculptural_columns() -> void:
    for z in [-4.5, -1.5, 1.5, 4.5]:
        # Ground-level support.
        add_piece(
            Vector3(-5.55, 1.65, z),
            Vector3(0.50, 3.30, 0.55)
        )

        # Sculptural inclined transition.
        add_beam(
            Vector3(-5.55, 3.30, z),
            Vector3(-6.30, 5.40, z),
            0.55,
            0.65
        )

        # Upper vertical concrete fin.
        add_piece(
            Vector3(-6.30, 11.70, z),
            Vector3(0.55, 12.60, 0.65)
        )


func create_roof() -> void:
    add_piece(
        Vector3(-0.40, HEIGHT + 0.40, 0),
        Vector3(13.60, 0.32, 12.60)
    )


func add_beam(
    start: Vector3,
    finish: Vector3,
    width: float,
    depth: float
) -> void:
    var direction := finish - start

    var rotation := Basis(
        Quaternion(Vector3.UP, direction.normalized())
    )

    add_piece(
        (start + finish) * 0.5,
        Vector3(width, direction.length(), depth),
        rotation
    )


func add_piece(
    center: Vector3,
    dimensions: Vector3,
    rotation: Basis = Basis.IDENTITY
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = dimensions

    var pose := Transform3D(rotation, center)

    var arrays := mesh.get_mesh_arrays()

    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
    var uv := PackedVector2Array()

    uv.resize(vertices.size())

    const TEXTURE_SIZE := 2.0

    for i in range(vertices.size()):
        var p := vertices[i]
        var n := normals[i].abs()

        if n.y >= n.x and n.y >= n.z:
            uv[i] = Vector2(p.x, p.z) / TEXTURE_SIZE
        elif n.x >= n.z:
            uv[i] = Vector2(p.z, p.y) / TEXTURE_SIZE
        else:
            uv[i] = Vector2(p.x, p.y) / TEXTURE_SIZE

    arrays[Mesh.ARRAY_TEX_UV] = uv

    var textured_mesh := ArrayMesh.new()
    textured_mesh.add_surface_from_arrays(
        Mesh.PRIMITIVE_TRIANGLES,
        arrays
    )

    surface.append_from(textured_mesh, 0, pose)

    var shape := BoxShape3D.new()
    shape.size = dimensions

    var collider := CollisionShape3D.new()
    collider.shape = shape
    collider.transform = pose

    body.add_child(collider)

    pieces += 1


func create_closed_facade() -> void:
    var concrete := preload(
        "res://assets/materials/environment/corp_concrete_shared.tres"
    )

    var glass := StandardMaterial3D.new()
    glass.albedo_color = Color("#202d36")
    glass.metallic = 0.0
    glass.roughness = 0.72
    glass.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
    glass.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

    var walls := SurfaceTool.new()
    walls.begin(Mesh.PRIMITIVE_TRIANGLES)

    var windows := SurfaceTool.new()
    windows.begin(Mesh.PRIMITIVE_TRIANGLES)

    var frames := SurfaceTool.new()
    frames.begin(Mesh.PRIMITIVE_TRIANGLES)

    var frame_material := StandardMaterial3D.new()
    frame_material.albedo_color = Color("#596168")
    frame_material.roughness = 0.9
    frame_material.metallic = 0.0

    var wall_body := StaticBody3D.new()
    wall_body.name = "FacadePhysics"
    root.add_child(wall_body)

    # Front faces positive Z.
    const EDGE := 5.34
    const THICKNESS := 0.12

    for level in range(FLOORS):
        var bottom := float(level) * FLOOR_HEIGHT + 0.24
        var height := FLOOR_HEIGHT - 0.24

        # Left, right and rear facades.
        for face in range(3):
            var angle := 0.0

            if face == 0:
                angle = PI / 2.0
            elif face == 1:
                angle = -PI / 2.0
            else:
                angle = PI if CORP_FRONT_SIDE > 0.0 else 0.0

            var basis := Basis(Vector3.UP, angle)
            var length := 10.56 if face < 2 else 10.80

            var sill := 1.05
            var window_height := 0.95
            var upper := height - sill - window_height
            var margin := 0.75

            # Lower concrete wall.
            append_corp_panel(
                walls,
                wall_body,
                basis,
                Vector3(0, bottom + sill * 0.5, EDGE),
                Vector3(length, sill, THICKNESS),
                true
            )

            # Upper concrete wall.
            append_corp_panel(
                walls,
                wall_body,
                basis,
                Vector3(
                    0,
                    bottom + sill + window_height + upper * 0.5,
                    EDGE
                ),
                Vector3(length, upper, THICKNESS),
                true
            )

            # Concrete window borders.
            for side in [-1.0, 1.0]:
                append_corp_panel(
                    walls,
                    wall_body,
                    basis,
                    Vector3(
                        side * (length - margin) * 0.5,
                        bottom + sill + window_height * 0.5,
                        EDGE
                    ),
                    Vector3(margin, window_height, THICKNESS),
                    true
                )

            # Recessed opaque window.
            append_corp_panel(
                windows,
                wall_body,
                basis,
                Vector3(
                    0,
                    bottom + sill + window_height * 0.5,
                    EDGE - 0.035
                ),
                Vector3(
                    length - margin * 2.0,
                    window_height,
                    THICKNESS
                ),
                false
            )

        # Main corporate facade.
        var front_basis := Basis(
            Vector3.UP,
            0.0 if CORP_FRONT_SIDE > 0.0 else PI
        )

        if level == 0:
            create_corp_entrance(
                walls, windows, frames,
                wall_body, front_basis
            )
        else:
            append_corp_panel(
                windows,
                wall_body,
                front_basis,
                Vector3(0, bottom + height * 0.5, EDGE),
                Vector3(10.80, height, THICKNESS),
                false
            )

            for x in [-3.6, -1.8, 0.0, 1.8, 3.6]:
                append_corp_panel(
                    frames,
                    wall_body,
                    front_basis,
                    Vector3(
                        float(x),
                        bottom + height * 0.5,
                        EDGE + 0.085
                    ),
                    Vector3(0.055, height, 0.05),
                    false
                )

    frames.set_material(frame_material)

    var frame_visual := MeshInstance3D.new()
    frame_visual.name = "CorporateEntranceFrames"
    frame_visual.mesh = frames.commit()
    frame_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(frame_visual)

    create_corp_facade_collision(wall_body)
    create_corp_sign()

    walls.set_material(concrete)
    windows.set_material(glass)

    var wall_visual := MeshInstance3D.new()
    wall_visual.name = "CorporateConcreteFacade"
    wall_visual.mesh = walls.commit()
    wall_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(wall_visual)

    var glass_visual := MeshInstance3D.new()
    glass_visual.name = "CorporateOpaqueWindows"
    glass_visual.mesh = windows.commit()
    glass_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(glass_visual)

    print("[CorpFacadeV5] Concrete and opaque windows")
    print("[CorpFacadeV5] Visual batches: 3")
    print("[CorpOrientation] Main facade: +Z")


func append_corp_panel(
    target: SurfaceTool,
    _physics_body: StaticBody3D,
    basis: Basis,
    center: Vector3,
    dimensions: Vector3,
    textured: bool
) -> void:
    var mesh := BoxMesh.new()
    mesh.size = dimensions

    var pose := Transform3D(basis, basis * center)

    if textured:
        var arrays := mesh.get_mesh_arrays()
        var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
        var uv := PackedVector2Array()
        uv.resize(vertices.size())

        for i in range(vertices.size()):
            var p := vertices[i] + center
            var n := normals[i].abs()

            if n.y >= n.x and n.y >= n.z:
                uv[i] = Vector2(p.x, p.z) / 2.0
            elif n.x >= n.z:
                uv[i] = Vector2(p.z, p.y) / 2.0
            else:
                uv[i] = Vector2(p.x, p.y) / 2.0

        arrays[Mesh.ARRAY_TEX_UV] = uv

        var textured_mesh := ArrayMesh.new()
        textured_mesh.add_surface_from_arrays(
            Mesh.PRIMITIVE_TRIANGLES,
            arrays
        )

        target.append_from(textured_mesh, 0, pose)
    else:
        target.append_from(mesh, 0, pose)




func create_corp_entrance(
    walls: SurfaceTool,
    windows: SurfaceTool,
    frames: SurfaceTool,
    physics_body: StaticBody3D,
    basis: Basis
) -> void:
    const EDGE := 5.34

    # Concrete beside the double doors.
    for side in [-1.0, 1.0]:
        append_corp_panel(
            walls, physics_body, basis,
            Vector3(float(side) * 3.45, 1.92, EDGE),
            Vector3(3.90, 3.36, 0.12),
            true
        )

    # Concrete header above the entrance.
    append_corp_panel(
        walls, physics_body, basis,
        Vector3(0, 3.22, EDGE),
        Vector3(3.0, 0.76, 0.12),
        true
    )

    # Static opaque double doors.
    for side in [-1.0, 1.0]:
        append_corp_panel(
            windows, physics_body, basis,
            Vector3(float(side) * 0.75, 1.54, EDGE),
            Vector3(1.50, 2.60, 0.10),
            false
        )

    # Vertical door frames.
    for x in [-1.47, 0.0, 1.47]:
        append_corp_panel(
            frames, physics_body, basis,
            Vector3(float(x), 1.54, EDGE + 0.085),
            Vector3(0.06, 2.60, 0.05),
            false
        )

    # Upper and lower door frames.
    for y in [0.27, 2.81]:
        append_corp_panel(
            frames, physics_body, basis,
            Vector3(0, float(y), EDGE + 0.085),
            Vector3(3.0, 0.06, 0.05),
            false
        )

    # Door handles.
    for side in [-1.0, 1.0]:
        append_corp_panel(
            frames, physics_body, basis,
            Vector3(float(side) * 0.18, 1.40, EDGE + 0.15),
            Vector3(0.055, 0.38, 0.075),
            false
        )

    # Concrete canopy.
    append_corp_panel(
        walls, physics_body, basis,
        Vector3(0, 2.96, 6.0),
        Vector3(4.2, 0.18, 1.20),
        true
    )


func create_corp_sign() -> void:
    var sign := Label3D.new()
    sign.name = "CorpEntranceSign"
    sign.text = "C O R P"
    sign.font_size = 96
    sign.pixel_size = 0.006
    sign.modulate = Color("#e5e8eb")
    sign.outline_size = 0
    sign.shaded = false
    sign.double_sided = false
    sign.no_depth_test = false
    sign.position = Vector3(
        0, 3.30, CORP_FRONT_SIDE * 5.43
    )
    sign.rotation.y = (
        0.0 if CORP_FRONT_SIDE > 0.0 else PI
    )

    root.add_child(sign)


func create_corp_facade_collision(
    physics_body: StaticBody3D
) -> void:
    # Four continuous exterior walls.
    for side in [-1.0, 1.0]:
        add_corp_wall_collision(
            physics_body,
            Vector3(float(side) * 5.34, 9.12, 0),
            Vector3(0.12, 17.76, 10.56)
        )

        add_corp_wall_collision(
            physics_body,
            Vector3(0, 9.12, float(side) * 5.34),
            Vector3(10.80, 17.76, 0.12)
        )

    # Entrance canopy collision.
    add_corp_wall_collision(
        physics_body,
        Vector3(
            0, 2.96, CORP_FRONT_SIDE * 6.0
        ),
        Vector3(4.2, 0.18, 1.20)
    )

    print("[CorpFacadeV5] Facade collision shapes: 5")


func add_corp_wall_collision(
    physics_body: StaticBody3D,
    center: Vector3,
    dimensions: Vector3
) -> void:
    var shape := BoxShape3D.new()
    shape.size = dimensions

    var collider := CollisionShape3D.new()
    collider.shape = shape
    collider.position = center

    physics_body.add_child(collider)
