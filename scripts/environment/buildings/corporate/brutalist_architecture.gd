extends RefCounted

const WIDTH := 12.0
const DEPTH := 12.0
const FLOORS := 5
const FLOOR_HEIGHT := 3.6
const HEIGHT := FLOORS * FLOOR_HEIGHT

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

    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#a5a49d")
    material.roughness = 1.0
    material.metallic = 0.0
    material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

    surface.set_material(material)

    var visual := MeshInstance3D.new()
    visual.name = "ConcreteStructure"
    visual.mesh = surface.commit()
    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    root.add_child(visual)

    print("[CorpStructure] Structural pieces: ", pieces)
    print("[CorpStructure] Triangles: ", pieces * 12)
    print("[CorpStructure] Visual batches: 1")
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

    surface.append_from(mesh, 0, pose)

    var shape := BoxShape3D.new()
    shape.size = dimensions

    var collider := CollisionShape3D.new()
    collider.shape = shape
    collider.transform = pose

    body.add_child(collider)

    pieces += 1
