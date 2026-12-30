extends Node3D

const Layout = preload(
    "res://scripts/environment/laboratory/laboratory_layout.gd"
)

const Entrance = preload(
    "res://scripts/environment/laboratory/laboratory_entrance.gd"
)

const Interior = preload(
    "res://scripts/environment/laboratory/laboratory_interior.gd"
)

const VisibilityController = preload(
    "res://scripts/environment/laboratory/laboratory_visibility.gd"
)

const Parking = preload(
    "res://scripts/environment/laboratory/laboratory_parking.gd"
)

const Exterior = preload(
    "res://scripts/environment/laboratory/laboratory_exterior.gd"
)

const Security = preload(
    "res://scripts/environment/laboratory/laboratory_security.gd"
)

const Facade = preload(
    "res://scripts/environment/laboratory/laboratory_facade.gd"
)

const Geometry = preload(
    "res://scripts/environment/subway/subway_geometry.gd"
)

const CONCRETE = preload(
    "res://assets/materials/environment/building_concrete.tres"
)


func _ready() -> void:
    create_foundation()

    var interior := Interior.new()
    interior.name = "LaboratoryInterior"
    add_child(interior)

    if "--enable-laboratory-culling" in OS.get_cmdline_user_args():
        var controller := VisibilityController.new()
        controller.name = "LaboratoryVisibility"
        controller.configure(interior)
        add_child(controller)

    var entrance := Entrance.new()
    entrance.name = "LaboratoryEntrance"
    add_child(entrance)

    var parking := Parking.new()
    parking.name = "LaboratoryParking"
    add_child(parking)

    var exterior := Exterior.new()
    exterior.name = "LaboratoryExterior"
    add_child(exterior)

    var security := Security.new()
    security.name = "LaboratorySecurity"
    add_child(security)

    var facade := Facade.new()
    facade.name = "LaboratoryFacade"
    add_child(facade)

    print("[Laboratory] Facility initialized.")


func create_foundation() -> void:
    Geometry.box(
        self,
        Vector3(
            0.0,
            Layout.UNDERGROUND_HEIGHT - 0.2,
            0.0
        ),
        Vector3(
            Layout.INTERIOR_SIZE.x,
            0.4,
            Layout.INTERIOR_SIZE.y
        ),
        CONCRETE
    )
