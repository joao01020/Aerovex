extends RefCounted

const BOARD_TEXTURE = preload(
    "res://assets/textures/environment/investigation/investigation_board.png"
)

const BOARD_WIDTH := 2.10
const BOARD_HEIGHT := 1.40
const FRAME_MARGIN := 0.035
const FRAME_DEPTH := 0.035


func generate(
    residence: Node3D,
    origin: Vector3
) -> void:
    var root := Node3D.new()
    root.name = "InvestigationBoard"
    root.position = origin

    residence.add_child(root)

    create_frame(root)
    create_picture(root)

    print("[InvestigationBoard] Initialized.")


func create_frame(parent: Node3D) -> void:
    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#392e25")
    material.roughness = 0.95

    var mesh := BoxMesh.new()

    mesh.size = Vector3(
        BOARD_WIDTH + FRAME_MARGIN * 2.0,
        BOARD_HEIGHT + FRAME_MARGIN * 2.0,
        FRAME_DEPTH
    )

    mesh.material = material

    var visual := MeshInstance3D.new()
    visual.name = "BoardFrame"
    visual.mesh = mesh

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    parent.add_child(visual)


func create_picture(parent: Node3D) -> void:
    var material := StandardMaterial3D.new()

    material.albedo_texture = BOARD_TEXTURE
    material.roughness = 1.0
    material.metallic = 0.0

    material.texture_filter = (
        BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    )

    var mesh := QuadMesh.new()
    mesh.size = Vector2(BOARD_WIDTH, BOARD_HEIGHT)
    mesh.material = material

    var visual := MeshInstance3D.new()
    visual.name = "InvestigationPicture"
    visual.mesh = mesh

    visual.position.z = FRAME_DEPTH * 0.5 + 0.002

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    parent.add_child(visual)
