extends Node3D

const CeilingLight = preload(
    "res://scripts/environment/props/ceiling_light.gd"
)

@export var width: float = 12.0
@export var depth: float = 10.0
@export var tile_size: float = 0.6

@export var active_light_limit: int = 4

const TILE := Color("#d1d5d7")
const FRAME := Color("#92999e")
const VENT := Color("#646e76")
const DARK := Color("#303a42")

var batches: Dictionary = {}

var fixtures: Array[CeilingLight] = []

var powered: bool = true


func _ready() -> void:
    width = maxf(width, 2.4)
    depth = maxf(depth, 2.4)
    tile_size = clampf(tile_size, 0.3, 1.2)

    create_tiles()
    create_lights()
    create_ventilation()

    flush_batches()


func box(
    location: Vector3,
    dimensions: Vector3,
    color: Color
) -> void:
    if not batches.has(color):
        batches[color] = []

    batches[color].append(
        Transform3D(
            Basis.IDENTITY.scaled(dimensions),
            location
        )
    )


func flush_batches() -> void:
    for color in batches:
        var material := StandardMaterial3D.new()

        material.albedo_color = color
        material.roughness = 0.9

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


func create_tiles() -> void:
    var columns := ceili(width / tile_size)
    var rows := ceili(depth / tile_size)

    var tile_width := width / float(columns)
    var tile_depth := depth / float(rows)

    for column in range(columns):
        for row in range(rows):
            var x := (
                -width / 2.0
                + (float(column) + 0.5) * tile_width
            )

            var z := (
                -depth / 2.0
                + (float(row) + 0.5) * tile_depth
            )

            box(
                Vector3(x, 0.025, z),
                Vector3(
                    tile_width - 0.012,
                    0.05,
                    tile_depth - 0.012
                ),
                TILE
            )

    for column in range(columns + 1):
        var x := (
            -width / 2.0
            + float(column) * tile_width
        )

        box(
            Vector3(x, 0, 0),
            Vector3(0.018, 0.025, depth),
            FRAME
        )

    for row in range(rows + 1):
        var z := (
            -depth / 2.0
            + float(row) * tile_depth
        )

        box(
            Vector3(0, 0, z),
            Vector3(width, 0.025, 0.018),
            FRAME
        )


func create_lights() -> void:
    var columns := maxi(1, floori(width / 3.0))
    var rows := maxi(1, floori(depth / 3.0))

    var real_light_count: int = 0

    for row in range(rows):
        for column in range(columns):
            var x := (
                -width / 2.0
                + (float(column) + 0.5)
                * width / float(columns)
            )

            var z := (
                -depth / 2.0
                + (float(row) + 0.5)
                * depth / float(rows)
            )

            var fixture := CeilingLight.new()

            fixture.position = Vector3(x, 0, z)

            fixture.powered = (
                (column + row) % 2 == 0
            )

            fixture.emit_light = (
                fixture.powered
                and real_light_count < active_light_limit
            )

            if fixture.emit_light:
                real_light_count += 1

            add_child(fixture)
            fixtures.append(fixture)


func create_ventilation() -> void:
    for x in [-width * 0.25, width * 0.25]:
        for z in [-depth * 0.3, depth * 0.3]:
            create_vent(Vector3(x, -0.025, z))


func create_vent(location: Vector3) -> void:
    box(
        location,
        Vector3(0.52, 0.04, 0.52),
        VENT
    )

    box(
        location + Vector3(0, -0.025, 0),
        Vector3(0.44, 0.015, 0.44),
        DARK
    )

    for index in range(12):
        box(
            location + Vector3(
                -0.20 + float(index) * 0.036,
                -0.038,
                0
            ),
            Vector3(0.016, 0.012, 0.44),
            VENT
        )


func set_power(value: bool) -> void:
    powered = value

    for fixture in fixtures:
        fixture.set_power(value)


func restore_night_pattern() -> void:
    powered = true

    var columns := maxi(1, floori(width / 3.0))

    for index in range(fixtures.size()):
        var column := index % columns
        var row := floori(float(index) / float(columns))

        fixtures[index].set_power(
            (column + row) % 2 == 0
        )


func get_fixture_count() -> int:
    return fixtures.size()


func get_active_light_count() -> int:
    var count: int = 0

    for fixture in fixtures:
        if fixture.powered and fixture.emit_light:
            count += 1

    return count
