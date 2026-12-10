extends Node3D

enum StorageType {
    FILING_CABINET,
    BOOKSHELF,
    CUPBOARD
}

@export var storage_type: StorageType = StorageType.FILING_CABINET
@export var storage_seed: int = 2026

const METAL := Color("#858e96")
const DARK := Color("#343c43")
const SILVER := Color("#b9c0c5")
const WOOD := Color("#a18b70")
const DARK_WOOD := Color("#78664f")
const PAPER := Color("#dedbd0")
const CARDBOARD := Color("#a58b65")

const FOLDER_COLORS: Array[Color] = [
    Color("#354f69"),
    Color("#496451"),
    Color("#804747"),
    Color("#8b7950"),
    Color("#4d5159")
]

var batches: Dictionary = {}
var rng := RandomNumberGenerator.new()

var dimensions: Vector3 = Vector3.ONE


func _ready() -> void:
    rng.seed = storage_seed

    match storage_type:
        StorageType.FILING_CABINET:
            create_filing_cabinet()

        StorageType.BOOKSHELF:
            create_bookshelf()

        StorageType.CUPBOARD:
            create_cupboard()

    flush_batches()
    create_collision()


func box(
    location: Vector3,
    size: Vector3,
    color: Color,
    yaw: float = 0.0
) -> void:
    if not batches.has(color):
        batches[color] = []

    var basis := Basis(
        Vector3.UP,
        deg_to_rad(yaw)
    ).scaled_local(size)

    batches[color].append(
        Transform3D(basis, location)
    )


func flush_batches() -> void:
    for color in batches:
        var material := StandardMaterial3D.new()

        material.albedo_color = color
        material.roughness = 0.85

        var mesh := BoxMesh.new()

        mesh.size = Vector3.ONE
        mesh.material = material

        var multimesh := MultiMesh.new()

        multimesh.transform_format = (
            MultiMesh.TRANSFORM_3D
        )

        multimesh.mesh = mesh

        var transforms: Array = batches[color]

        multimesh.instance_count = transforms.size()

        for index in range(transforms.size()):
            multimesh.set_instance_transform(
                index,
                transforms[index]
            )

        var visual := MultiMeshInstance3D.new()

        visual.multimesh = multimesh

        visual.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        add_child(visual)

    batches.clear()


func create_filing_cabinet() -> void:
    dimensions = Vector3(0.48, 1.42, 0.62)

    box(
        Vector3(0, 0.71, 0),
        dimensions,
        METAL
    )

    box(
        Vector3(0, 0.035, 0),
        Vector3(0.43, 0.07, 0.57),
        DARK
    )

    for index in range(4):
        var y := 0.23 + float(index) * 0.33

        box(
            Vector3(0, y, -0.315),
            Vector3(0.44, 0.31, 0.025),
            DARK
        )

        box(
            Vector3(0, y, -0.33),
            Vector3(0.42, 0.29, 0.015),
            METAL
        )

        # Drawer handle.
        box(
            Vector3(0, y + 0.035, -0.36),
            Vector3(0.15, 0.025, 0.025),
            SILVER
        )

        for x in [-0.06, 0.06]:
            box(
                Vector3(x, y + 0.035, -0.345),
                Vector3(0.025, 0.025, 0.035),
                SILVER
            )

        # Document identification label.
        box(
            Vector3(0, y + 0.10, -0.341),
            Vector3(0.10, 0.045, 0.005),
            DARK
        )

        box(
            Vector3(0, y + 0.10, -0.345),
            Vector3(0.085, 0.032, 0.004),
            PAPER
        )

        for line in range(2):
            box(
                Vector3(
                    0,
                    y + 0.095 + float(line) * 0.01,
                    -0.348
                ),
                Vector3(0.055, 0.002, 0.002),
                DARK
            )

    # Lock.
    box(
        Vector3(0.16, 1.36, -0.32),
        Vector3(0.025, 0.025, 0.012),
        SILVER
    )


func create_bookshelf() -> void:
    dimensions = Vector3(1.20, 2.0, 0.36)

    for x in [-0.58, 0.58]:
        box(
            Vector3(x, 1.0, 0),
            Vector3(0.04, 2.0, 0.36),
            WOOD
        )

    box(
        Vector3(0, 1.0, 0.17),
        Vector3(1.12, 2.0, 0.02),
        DARK_WOOD
    )

    for index in range(6):
        var y := 0.02 + float(index) * 0.392

        box(
            Vector3(0, y, 0),
            Vector3(1.12, 0.04, 0.36),
            WOOD
        )

        if index < 5:
            populate_shelf(y + 0.02, index)


func populate_shelf(
    base_y: float,
    shelf_index: int
) -> void:
    if shelf_index == 0:
        for index in range(3):
            create_archive_box(
                Vector3(
                    -0.36 + float(index) * 0.36,
                    base_y,
                    0
                )
            )

        return

    var cursor: float = -0.53

    while cursor < 0.45:
        var book_width := rng.randf_range(0.045, 0.095)
        var book_height := rng.randf_range(0.23, 0.32)

        if cursor + book_width > 0.54:
            break

        var color := FOLDER_COLORS[
            rng.randi_range(0, FOLDER_COLORS.size() - 1)
        ]

        create_folder(
            Vector3(
                cursor + book_width / 2.0,
                base_y,
                -0.025
            ),
            book_width,
            book_height,
            color
        )

        cursor += book_width + rng.randf_range(
            0.006,
            0.025
        )


func create_folder(
    origin: Vector3,
    folder_width: float,
    folder_height: float,
    color: Color
) -> void:
    box(
        origin + Vector3(0, folder_height / 2.0, 0),
        Vector3(folder_width, folder_height, 0.25),
        color
    )

    box(
        origin + Vector3(0, folder_height / 2.0, 0.12),
        Vector3(
            folder_width * 0.78,
            folder_height - 0.025,
            0.015
        ),
        PAPER
    )

    # Spine identification label.
    box(
        origin + Vector3(0, folder_height * 0.72, -0.127),
        Vector3(folder_width * 0.72, 0.065, 0.004),
        PAPER
    )

    for index in range(3):
        box(
            origin + Vector3(
                0,
                folder_height * 0.72
                    - 0.015 + float(index) * 0.012,
                -0.130
            ),
            Vector3(folder_width * 0.45, 0.003, 0.002),
            DARK
        )

    box(
        origin + Vector3(0, 0.045, -0.128),
        Vector3(0.018, 0.018, 0.005),
        DARK
    )


func create_archive_box(origin: Vector3) -> void:
    box(
        origin + Vector3(0, 0.13, 0),
        Vector3(0.31, 0.26, 0.28),
        CARDBOARD
    )

    box(
        origin + Vector3(0, 0.255, 0),
        Vector3(0.33, 0.035, 0.30),
        CARDBOARD.darkened(0.12)
    )

    box(
        origin + Vector3(0, 0.15, -0.142),
        Vector3(0.13, 0.065, 0.004),
        PAPER
    )

    box(
        origin + Vector3(0, 0.20, -0.144),
        Vector3(0.075, 0.022, 0.004),
        DARK
    )


func create_cupboard() -> void:
    dimensions = Vector3(1.0, 1.85, 0.48)

    box(
        Vector3(0, 0.925, 0),
        dimensions,
        WOOD
    )

    box(
        Vector3(0, 0.05, 0),
        Vector3(0.94, 0.10, 0.42),
        DARK_WOOD
    )

    for side in [-1.0, 1.0]:
        box(
            Vector3(side * 0.245, 0.96, -0.245),
            Vector3(0.48, 1.70, 0.025),
            DARK_WOOD
        )

        box(
            Vector3(side * 0.245, 0.96, -0.26),
            Vector3(0.46, 1.68, 0.015),
            WOOD
        )

        box(
            Vector3(side * 0.065, 0.96, -0.295),
            Vector3(0.025, 0.23, 0.025),
            SILVER
        )

        for y in [0.87, 1.05]:
            box(
                Vector3(side * 0.065, y, -0.28),
                Vector3(0.025, 0.025, 0.04),
                SILVER
            )

    box(
        Vector3(0.065, 0.79, -0.27),
        Vector3(0.025, 0.025, 0.012),
        SILVER
    )


func create_collision() -> void:
    var body := StaticBody3D.new()

    body.name = "StorageCollision"

    add_child(body)

    body.position.y = dimensions.y / 2.0

    var shape := BoxShape3D.new()

    shape.size = dimensions + Vector3(0, 0, 0.08)

    var collider := CollisionShape3D.new()

    collider.shape = shape

    body.add_child(collider)


func get_storage_type() -> String:
    match storage_type:
        StorageType.FILING_CABINET:
            return "filing_cabinet"

        StorageType.BOOKSHELF:
            return "bookshelf"

        StorageType.CUPBOARD:
            return "cupboard"

    return "unknown"


func get_information() -> Dictionary:
    return {
        "type": get_storage_type(),
        "dimensions": dimensions,
        "seed": storage_seed
    }
