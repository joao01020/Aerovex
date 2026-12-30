extends Node3D

const Geometry = preload(
    "res://scripts/environment/subway/subway_geometry.gd"
)

const CONCRETE = preload(
    "res://assets/materials/environment/building_concrete.tres"
)

const STEPS = preload(
    "res://assets/materials/environment/concrete_worn.tres"
)


func _ready() -> void:
    var metal := Geometry.material("#858e96")
    var sign_material = preload(
        "res://assets/materials/environment/subway_sign.tres"
    )

    var sign_frame := Geometry.material("#89949e")
    sign_frame.metallic = 0.7
    sign_frame.roughness = 0.4
    var luminous := Geometry.material("#e3edff", true)

    Geometry.stairs(
        self,
        Vector3(0, 0.2, -6),
        Vector3(0, -4, 2),
        3.6,
        24,
        STEPS
    )

    for side in [-1.0, 1.0]:
        Geometry.box(
            self,
            Vector3(side * 1.9, -1.6, -2),
            Vector3(0.2, 5.4, 8),
            CONCRETE
        )

        Geometry.box(
            self,
            Vector3(side * 1.9, 1.35, -2),
            Vector3(0.10, 0.10, 8),
            metal
        )

        for i in range(5):
            Geometry.box(
                self,
                Vector3(side * 1.9, 1.2, -6 + i * 2),
                Vector3(0.08, 0.4, 0.08),
                metal
            )

        var handrail := Geometry.box(
            self,
            Vector3(side * 1.72, -0.9, -2),
            Vector3(0.06, 0.06, 9.035),
            metal,
            false
        )

        handrail.rotation.x = atan2(4.2, 8.0)

        Geometry.box(
            self,
            Vector3(side * 1.85, 1.45, -6),
            Vector3(0.12, 2.5, 0.12),
            metal
        )

    Geometry.box(
        self,
        Vector3(0, -2.1, -6.1),
        Vector3(4, 4.2, 0.2),
        CONCRETE
    )

    Geometry.box(
        self,
        Vector3(0, 0.25, 2),
        Vector3(4, 1.7, 0.2),
        CONCRETE
    )

    Geometry.box(
        self,
        Vector3(0, 2.65, -6),
        Vector3(3.7, 0.65, 0.16),
        sign_material
    )

    # Metallic sign frame.
    for side in [-1.0, 1.0]:
        Geometry.box(
            self,
            Vector3(0, 2.65 + side * 0.345, -6),
            Vector3(3.78, 0.04, 0.20),
            sign_frame, false
        )

        Geometry.box(
            self,
            Vector3(side * 1.87, 2.65, -6),
            Vector3(0.04, 0.65, 0.20),
            sign_frame, false
        )

    Geometry.text(
        self, "ESTAÇÃO DE TREM",
        Vector3(0, 2.65, -6.09),
        80, 0.004, PI
    )

    Geometry.text(
        self, "ESTAÇÃO DE TREM",
        Vector3(0, 2.65, -5.91),
        80, 0.004
    )

    for z in [-3.5, 0.5]:
        Geometry.box(
            self,
            Vector3(-1.78, -0.5, z),
            Vector3(0.04, 0.12, 0.65),
            luminous,
            false
        )

    Geometry.sloped_solid(
        self,
        -1.8, 1.8,
        -6.0, 2.0,
        -0.2, -4.4,
        0.2,
        CONCRETE
    )

    print("[SubwayEntrance] Entrance initialized.")
