extends "res://scripts/environment/laboratory/laboratory_research.gd"

const Geometry = preload(
    "res://scripts/environment/subway/subway_geometry.gd"
)


func _ready() -> void:
    materials["yellow"] = create_material("#d8ae32")
    materials["black"] = create_material("#252a2e")

    create_sector_sign(
        Vector3(-9.0, -1.5, 0.16),
        "01 - SALA DE SERVIDORES"
    )

    create_sector_sign(
        Vector3(7.5, -1.5, 0.16),
        "02 - LABORATORIO DE PESQUISA"
    )

    create_sector_sign(
        Vector3(0.0, -1.5, 6.84),
        "03 - CENTRAL DE CONTROLE",
        PI
    )

    create_warning_strip(
        Vector3(-8.8, -3.9, 0.16),
        4.0
    )

    create_warning_strip(
        Vector3(7.5, -3.9, 0.16),
        6.0
    )

    create_warning_strip(
        Vector3(-7.0, -3.9, 6.84),
        7.0
    )

    create_warning_strip(
        Vector3(7.0, -3.9, 6.84),
        7.0
    )

    create_batches()

    print("[LaboratorySignage] Sector signs: 3")


func create_sector_sign(
    center: Vector3,
    message: String,
    angle: float = 0.0
) -> void:
    var direction := 1.0 if angle == 0.0 else -1.0

    add_instance(
        "black",
        center,
        Vector3(2.9, 0.45, 0.025)
    )

    add_instance(
        "yellow",
        center + Vector3(-1.35, 0, direction * 0.02),
        Vector3(0.10, 0.38, 0.01)
    )

    Geometry.text(
        self,
        message,
        center + Vector3(0, 0, direction * 0.025),
        48,
        0.0018,
        angle
    )


func create_warning_strip(
    center: Vector3,
    length: float
) -> void:
    var count := ceili(length / 0.25)
    var width := length / float(count)

    for i in range(count):
        var position := center + Vector3(
            -length * 0.5 + width * (float(i) + 0.5),
            0,
            0
        )

        var transform := Transform3D(
            Basis(Vector3.FORWARD, deg_to_rad(25.0))
                .scaled(Vector3(width * 0.85, 0.20, 0.012)),
            position
        )

        var group := "yellow" if i % 2 == 0 else "black"

        if not batches.has(group):
            batches[group] = []

        batches[group].append(transform)
