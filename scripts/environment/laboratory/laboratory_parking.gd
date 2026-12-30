extends Node3D

const Layout = preload(
    "res://scripts/environment/laboratory/laboratory_layout.gd"
)

const LINE_WIDTH := 0.10
const LINE_HEIGHT := 0.01
const PARKING_Y := Layout.SURFACE_HEIGHT + 0.015

var line_transforms: Array[Transform3D] = []


func _ready() -> void:
    create_parking_row(-9.5)
    create_parking_row(9.5)
    create_line_batch()

    print("[LaboratoryParking] Spaces: ", Layout.PARKING_SPACES)
    print("[LaboratoryParking] Batched lines: ",
        line_transforms.size())


func create_parking_row(center_x: float) -> void:
    var count := int(Layout.PARKING_SPACES / 2.0)
    var width := Layout.PARKING_SPACE_WIDTH
    var length := Layout.PARKING_SPACE_LENGTH
    var start_z := -7.0

    for i in range(count + 1):
        add_line(
            Vector3(
                center_x,
                PARKING_Y,
                start_z + float(i) * width
            ),
            Vector3(length, LINE_HEIGHT, LINE_WIDTH)
        )

    var outer_x := center_x + signf(center_x) * length * 0.5

    add_line(
        Vector3(
            outer_x,
            PARKING_Y,
            start_z + float(count) * width * 0.5
        ),
        Vector3(
            LINE_WIDTH,
            LINE_HEIGHT,
            float(count) * width
        )
    )


func add_line(center: Vector3, size: Vector3) -> void:
    line_transforms.append(
        Transform3D(
            Basis.IDENTITY.scaled(size),
            center
        )
    )


func create_line_batch() -> void:
    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#d9d9d2")
    material.roughness = 1.0

    var mesh := BoxMesh.new()
    mesh.size = Vector3.ONE
    mesh.material = material

    var multimesh := MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = mesh
    multimesh.instance_count = line_transforms.size()

    for i in range(line_transforms.size()):
        multimesh.set_instance_transform(
            i,
            line_transforms[i]
        )

    var batch := MultiMeshInstance3D.new()
    batch.name = "ParkingMarkingsBatch"
    batch.multimesh = multimesh
    batch.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    add_child(batch)
