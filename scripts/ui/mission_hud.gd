extends CanvasLayer

const CircularMinimap = preload(
    "res://scripts/ui/circular_minimap.gd"
)

const NavigationService = preload(
    "res://scripts/navigation/navigation_service.gd"
)

const MissionWaypoint = preload(
    "res://scripts/navigation/mission_waypoint.gd"
)

const Mission = preload(
    "res://scripts/missions/mission.gd"
)

const NightReconnaissance = preload(
    "res://scripts/missions/contracts/night_reconnaissance.gd"
)

const ROUTE_UPDATE_INTERVAL: float = 0.25

@export var mission_target := Vector3(-54, 0, -36)

@onready var city = $"../City"
@onready var player: Node3D = $"../Player"
@onready var drone: Node3D = $"../Drone"
@onready var residence: Node3D = $"../PlayerResidence"
@onready var controls = $"../ControlManager"
@onready var mission_service = $"../MissionService"
@onready var desktop = $"../ComputerDesktop"
@onready var inventory = $"../PlayerInventory"

var navigation: NavigationService
var waypoint: MissionWaypoint
var minimap: CircularMinimap

var root: Control
var mission_indicator: Label

var animation: Tween
var interface_visible: bool = false

var route_elapsed: float = 0.0
var previous_drone_mode: bool = false

var current_mission_id: String = ""


func _ready() -> void:
    layer = 2

    var city_map = city.get_map_data()

    navigation = NavigationService.new(city_map)

    create_interface()

    minimap.initialize(city_map)
    minimap.clear_destination()
    mission_indicator.hide()

    root.hide()

    print("[Navigation] Mission HUD initialized")


func create_interface() -> void:
    root = Control.new()

    add_child(root)

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    root.mouse_filter = Control.MOUSE_FILTER_IGNORE

    minimap = CircularMinimap.new()

    root.add_child(minimap)

    minimap.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_LEFT
    )

    minimap.offset_left = 24
    minimap.offset_top = -204
    minimap.offset_right = 204
    minimap.offset_bottom = -24

    mission_indicator = Label.new()

    mission_indicator.text = "MISSÃO ATIVA"


    mission_indicator.add_theme_font_size_override(
        "font_size", 14
    )

    mission_indicator.add_theme_color_override(
        "font_color", Color("#71c9ae")
    )

    mission_indicator.mouse_filter = (
        Control.MOUSE_FILTER_IGNORE
    )

    root.add_child(mission_indicator)

    mission_indicator.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_LEFT
    )

    mission_indicator.offset_left = 24
    mission_indicator.offset_top = -258
    mission_indicator.offset_right = 324
    mission_indicator.offset_bottom = -216


func update_visibility(value: bool) -> void:
    if interface_visible == value:
        return

    interface_visible = value

    if animation != null and animation.is_valid():
        animation.kill()

    animation = create_tween()

    if value:
        root.modulate.a = 0.0
        root.show()

        animation.tween_property(
            root, "modulate:a", 1.0, 0.4
        )
    else:
        animation.tween_property(
            root, "modulate:a", 0.0, 0.4
        )

        animation.tween_callback(root.hide)


func update_waypoint(mission: Mission) -> void:
    if mission.state == Mission.State.READY_TO_SUBMIT:
        if (
            waypoint == null
            or waypoint.waypoint_type
            != MissionWaypoint.Type.RETURN_POINT
        ):
            waypoint = MissionWaypoint.new(
                "residence",
                "Residência",
                residence.global_position
                    + Vector3(0, 0, 6),
                MissionWaypoint.Type.RETURN_POINT
            )

            minimap.set_destination(waypoint.position)

            route_elapsed = ROUTE_UPDATE_INTERVAL

        mission_indicator.text = "RETORNE À RESIDÊNCIA"

        return

    if (
        waypoint == null
        or waypoint.waypoint_type
        != MissionWaypoint.Type.MISSION_TARGET
    ):
        waypoint = MissionWaypoint.new(
            "mission_target",
            "Destino",
            mission_target
        )

        minimap.set_destination(waypoint.position)

        route_elapsed = ROUTE_UPDATE_INTERVAL

    mission_indicator.text = "MISSÃO ATIVA\n" + mission.title


func _process(delta: float) -> void:
    if desktop.desktop_open or inventory.inventory_open:
        update_visibility(false)
        return

    var drone_mode: bool = (
        controls.current_mode == controls.ControlMode.DRONE
    )

    var tracked: Node3D = drone if drone_mode else player

    var forward := -tracked.global_transform.basis.z

    var heading := atan2(
        forward.x,
        -forward.z
    )

    minimap.set_tracking(
        tracked.global_position,
        heading
    )

    var manager = mission_service.get_manager()
    var mission: Mission = manager.get_active_mission()

    if (
        mission == null
        or mission.mission_id
        != NightReconnaissance.MISSION_ID
    ):
        if waypoint != null:
            waypoint = null
            minimap.clear_destination()

        mission_indicator.hide()

        current_mission_id = ""
        route_elapsed = ROUTE_UPDATE_INTERVAL
        previous_drone_mode = drone_mode

        update_visibility(true)

        return

    if current_mission_id != mission.mission_id:
        current_mission_id = mission.mission_id
        waypoint = null

    update_waypoint(mission)

    mission_indicator.show()

    minimap.set_distance(
        waypoint.get_horizontal_distance(
            tracked.global_position
        )
    )

    route_elapsed += delta

    if (
        route_elapsed >= ROUTE_UPDATE_INTERVAL
        or drone_mode != previous_drone_mode
        or not interface_visible
    ):
        route_elapsed = 0.0

        var route := navigation.calculate_world_route(
            tracked.global_position,
            waypoint.position,
            drone_mode
        )

        minimap.set_route(route)

    previous_drone_mode = drone_mode

    update_visibility(true)
