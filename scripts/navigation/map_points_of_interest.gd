extends RefCounted

const MapStyle = preload(
    "res://scripts/navigation/map_style.gd"
)

const SubstationLayout = preload(
    "res://scripts/environment/infrastructure/substation_layout.gd"
)

const SubwayLayout = preload(
    "res://scripts/environment/subway/subway_layout.gd"
)


static func get_points() -> Array[Dictionary]:
    return [
        {
            "id": "electrical_substation",
            "name": "Subestação elétrica",
            "category": "Infraestrutura energética",
            "position": Vector2(
                SubstationLayout.CENTER.x,
                SubstationLayout.CENTER.z
            ),
            "color": MapStyle.MISSION,
            "icon": "power"
        },
        {
            "id": "subway",
            "name": "Estação de metrô",
            "category": "Transporte público",
            "position": SubwayLayout.entrance_rect().get_center(),
            "color": MapStyle.INTEREST,
            "icon": "subway"
        }
    ]
