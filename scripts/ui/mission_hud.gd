extends CanvasLayer

const Mission02 = preload(
    "res://scripts/missions/contracts/mission_02.gd"
)

const MessageNotification = preload(
    "res://scripts/ui/message_notification.gd"
)

var message_notification: MessageNotification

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

signal startup_navigation_finished
var startup_navigation_complete := false
var mission_building: Node3D

@onready var city = $"../City"
@onready var player: Node3D = $"../Player"
@onready var drone: Node3D = $"../Drone"
@onready var residence: Node3D = $"../PlayerResidence"
@onready var controls = $"../ControlManager"
@onready var mission_service = $"../MissionService"
@onready var desktop = $"../ComputerDesktop"
@onready var inventory = $"../PlayerInventory"
@onready var tutorial = $"../TutorialService"

const FullWorldMap = preload(
    "res://scripts/ui/full_world_map.gd"
)

const WaypointManager = preload(
    "res://scripts/navigation/waypoint_manager.gd"
)

var full_map: FullWorldMap
var custom_waypoint := WaypointManager.new()

var map_open := false
var previous_mouse_mode: int
var previous_player_controls: bool
var previous_drone_mode_for_map: bool

var navigation: NavigationService
var waypoint: MissionWaypoint
var minimap: CircularMinimap

var root: Control
var mission_indicator: Label

const MissionProgressPanel = preload(
    "res://scripts/ui/mission_progress_panel.gd"
)

var mission_progress_panel: PanelContainer

var animation: Tween
var interface_visible: bool = false

var route_elapsed: float = 0.0
var previous_drone_mode: bool = false

var current_mission_id: String = ""


func _ready() -> void:
    layer = 2

    await city.wait_for_startup_generation()
    mission_building = $"../City/ReconnaissanceBuilding"

    var startup_tree: SceneTree = null
    if bool(city.get("startup_checkpoints_enabled")):
        startup_tree = get_tree()
        var startup := get_node_or_null("/root/StartupController")
        if startup != null:
            startup.call("report_city_progress", 40.0, "Preparando o mapa...")

    var city_map = await city.get_map_data(startup_tree)

    navigation = NavigationService.new(city_map)

    create_interface()
    create_message_notification()

    mission_progress_panel = MissionProgressPanel.new()

    root.add_child(mission_progress_panel)

    minimap.initialize(city_map)

    var map_layer := CanvasLayer.new()
    map_layer.name = "FullWorldMapLayer"
    map_layer.layer = 100
    add_child(map_layer)

    full_map = FullWorldMap.new()
    map_layer.add_child(full_map)

    full_map.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    full_map.initialize(
        city_map,
        minimap.renderer.surface_cache,
        custom_waypoint
    )

    full_map.destination_selected.connect(
        custom_waypoint.set_destination
    )

    full_map.destination_removed.connect(
        custom_waypoint.clear_destination
    )

    full_map.close_requested.connect(close_world_map)

    minimap.set_home_position(
        residence.global_position
    )
    minimap.clear_destination()
    mission_indicator.hide()

    root.hide()

    print("[Navigation] Mission HUD initialized")
    startup_navigation_complete = true
    startup_navigation_finished.emit()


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

    mission_indicator.offset_left = 220
    mission_indicator.offset_top = -155
    mission_indicator.offset_right = 540
    mission_indicator.offset_bottom = -105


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


func update_marker_priority() -> void:
    var prioritize_home: bool = (
        waypoint != null
        and waypoint.waypoint_id in [
            "residence",
            "incident_computer"
        ]
    )

    minimap.renderer.set_home_destination_priority(
        prioritize_home
    )


func clear_operation_waypoint() -> void:
    waypoint = null
    update_marker_priority()
    minimap.clear_destination()
    minimap.set_route(PackedVector2Array())
    route_elapsed = ROUTE_UPDATE_INTERVAL


func update_preparation_waypoint() -> void:
    if tutorial.get_current_step() != tutorial.Step.REACH_LAUNCH_AREA:
        if waypoint != null:
            clear_operation_waypoint()
        return

    var target_position: Vector3 = tutorial.get_launch_position()

    if waypoint == null or waypoint.waypoint_id != "launch_area":
        waypoint = MissionWaypoint.new(
            "launch_area",
            "Área de lançamento",
            target_position,
            MissionWaypoint.Type.CUSTOM,
            2.0
        )

        minimap.set_destination(target_position)
        route_elapsed = ROUTE_UPDATE_INTERVAL


func update_waypoint(mission: Mission) -> void:
    if mission.mission_id == Mission02.MISSION_ID:
        update_mission_02_waypoint(mission)
        return

    if tutorial.is_preparing_operation():
        update_preparation_waypoint()
        return

    var monitoring = mission.get_objective(
        NightReconnaissance.START_MONITORING
    )

    var capture = mission.get_objective(
        NightReconnaissance.CAPTURE_CREDENTIAL
    )

    var recovery = mission.get_objective(
        NightReconnaissance.RECOVER_DRONE
    )

    var target_id: String = "mission_target"
    var target_title: String = "Destino"
    var target_position: Vector3 = mission_building.global_position
    var target_type = MissionWaypoint.Type.MISSION_TARGET

    if monitoring != null and monitoring.is_completed():
        target_id = "residence"
        target_title = "Residência"
        target_position = (
            residence.global_position
            + Vector3(0, 0, 6)
        )
        target_type = MissionWaypoint.Type.RETURN_POINT

    if (
        capture != null
        and capture.is_completed()
        and recovery != null
        and not recovery.is_completed()
    ):
        target_id = "drone_recovery"
        target_title = "Drone"
        target_position = drone.global_position
        target_type = MissionWaypoint.Type.MISSION_TARGET

    if (
        tutorial.get_current_step()
            == tutorial.Step.RETURN_TO_LAUNCH_AREA
        or tutorial.get_current_step()
            == tutorial.Step.RECONNECT_DRONE
        or tutorial.get_current_step()
            == tutorial.Step.CHECK_CAPTURE
        or tutorial.get_current_step()
            == tutorial.Step.CLOSE_CAPTURE_TERMINAL
        or tutorial.is_recovery_step()
    ):
        target_id = "launch_area"
        target_title = "Área de lançamento"
        target_position = tutorial.get_launch_position()
        target_type = MissionWaypoint.Type.RETURN_POINT

    if (
        waypoint == null
        or waypoint.waypoint_id != target_id
        or waypoint.waypoint_type != target_type
        or waypoint.position.distance_to(target_position) > 1.0
    ):
        waypoint = MissionWaypoint.new(
            target_id,
            target_title,
            target_position,
            target_type
        )

        minimap.set_destination(waypoint.position)

        route_elapsed = ROUTE_UPDATE_INTERVAL


func _process(delta: float) -> void:
    if desktop.desktop_open or inventory.inventory_open:
        update_visibility(false)
        return

    var drone_mode: bool = (
        controls.current_mode == controls.ControlMode.DRONE
    )

    var tracked: Node3D = drone if drone_mode else player

    var forward := -tracked.global_transform.basis.z
    # The first-person camera controls the displayed walking heading.
    # Its horizontal projection avoids pitch changing the minimap direction.
    if not drone_mode:
        var view_camera := player.get_node_or_null("Head/PlayerCamera") as Camera3D
        if is_instance_valid(view_camera):
            var view_forward := -view_camera.global_transform.basis.z
            if Vector2(view_forward.x, view_forward.z).length_squared() > 0.0001:
                forward = view_forward

    var heading := atan2(
        forward.x,
        -forward.z
    )

    minimap.set_tracking(
        tracked.global_position,
        heading
    )

    full_map.update_tracking(
        tracked.global_position,
        heading
    )

    update_surveillance_radar(drone_mode)

    var home_offset := (
        residence.global_position
        - tracked.global_position
    )

    minimap.set_home_distance(
        Vector2(
            home_offset.x,
            home_offset.z
        ).length()
    )

    if mission_service.has_security_incident():
        update_incident_interface(drone_mode, tracked)
        return

    var manager = mission_service.get_manager()
    var mission: Mission = manager.get_active_mission()

    if (
        mission == null
        or mission.mission_id not in [
            NightReconnaissance.MISSION_ID,
            Mission02.MISSION_ID
        ]
    ):
        if waypoint != null:
            waypoint = null
            minimap.clear_destination()

        update_marker_priority()

        mission_indicator.hide()
        mission_progress_panel.update_mission(null, drone_mode)

        current_mission_id = ""
        route_elapsed = ROUTE_UPDATE_INTERVAL
        previous_drone_mode = drone_mode

        update_visibility(true)

        return

    if current_mission_id != mission.mission_id:
        current_mission_id = mission.mission_id
        waypoint = null

    update_waypoint(mission)
    update_marker_priority()

    mission_indicator.hide()

    update_progress_layout(drone_mode)

    mission_progress_panel.update_mission(
        mission,
        drone_mode,
        mission.mission_id == NightReconnaissance.MISSION_ID
        and tutorial.is_preparing_operation()
    )

    if waypoint == null:
        previous_drone_mode = drone_mode
        update_visibility(true)
        return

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


func update_progress_layout(drone_mode: bool) -> void:
    var viewport_width: float = (
        get_viewport().get_visible_rect().size.x
    )

    var panel_width: float = minf(
        350.0,
        viewport_width - 48.0
    )

    if drone_mode:
        mission_progress_panel.set_anchors_and_offsets_preset(
            Control.PRESET_BOTTOM_LEFT
        )

        mission_progress_panel.offset_left = 220
        mission_progress_panel.offset_right = 220 + panel_width
        mission_progress_panel.offset_top = -144
        mission_progress_panel.offset_bottom = -24

    else:
        mission_progress_panel.set_anchors_and_offsets_preset(
            Control.PRESET_TOP_LEFT
        )

        mission_progress_panel.offset_left = 24
        mission_progress_panel.offset_right = 24 + panel_width
        mission_progress_panel.offset_top = 24
        mission_progress_panel.offset_bottom = 144



var previous_radar_count: int = -1


func update_surveillance_radar(drone_mode: bool) -> void:
    var cameras: Array[Dictionary] = []

    var generator = get_node_or_null(
        "../SurveillanceGenerator"
    )

    if drone_mode and is_instance_valid(generator):
        var service = generator.get_surveillance()

        if is_instance_valid(service):
            for camera_id in service.get_camera_ids():
                var information: Dictionary = (
                    service.get_camera_information(camera_id)
                )

                if not information.is_empty():
                    cameras.append(information)

    if previous_radar_count != cameras.size():
        previous_radar_count = cameras.size()

        print(
            "[Radar] Drone mode: ", drone_mode,
            " | Cameras: ", cameras.size()
        )

    minimap.set_surveillance(
        cameras,
        maxf(0.0, drone.global_position.y)
    )


func update_incident_interface(
    drone_mode: bool,
    tracked: Node3D
) -> void:
    var incident = mission_service.get_security_incident()

    var state: int = incident.get_state()

    var target: Vector3 = incident.get_launch_position()
    var target_id: String = "incident_return"
    var target_title: String = "Ponto de lançamento"
    var instruction: String = ""
    var stage: int = 0

    match state:
        incident.State.RETURN_TO_LAUNCH:
            instruction = "Retorne ao ponto de lançamento."
            stage = 0

        incident.State.LAND_AND_DISARM:
            instruction = "Pouse e desligue os motores."
            stage = 1

        incident.State.COLLECT_DRONE:
            instruction = "Saia do controle remoto e recolha o drone."
            target = drone.global_position
            target_id = "incident_collection"
            target_title = "Drone"
            stage = 2

        incident.State.RETURN_TO_COMPUTER:
            instruction = "Retorne ao computador."
            target = residence.global_position + Vector3(0, 0, 6)
            target_id = "incident_computer"
            target_title = "Residência"
            stage = 3

        incident.State.REMOVE_EVIDENCE:
            instruction = "Verifique suas mensagens no computador."
            stage = 4

    mission_indicator.hide()

    update_progress_layout(drone_mode)

    var total_stages: int = 5

    if not incident.requires_drone_recovery():
        total_stages = 2
        stage = 0 if state == incident.State.RETURN_TO_COMPUTER else 1

    mission_progress_panel.update_incident(
        stage,
        instruction,
        drone_mode,
        total_stages
    )

    if state == incident.State.REMOVE_EVIDENCE:
        clear_operation_waypoint()
        update_visibility(true)
        return

    if (
        waypoint == null
        or waypoint.waypoint_id != target_id
        or waypoint.position.distance_to(target) > 1.0
    ):
        waypoint = MissionWaypoint.new(
            target_id,
            target_title,
            target,
            MissionWaypoint.Type.RETURN_POINT
        )

        minimap.set_destination(target)

    update_marker_priority()

    minimap.set_distance(
        waypoint.get_horizontal_distance(
            tracked.global_position
        )
    )

    minimap.set_route(PackedVector2Array())

    update_visibility(true)


func _input(event: InputEvent) -> void:
    if not event is InputEventKey:
        return

    if not event.pressed or event.echo:
        return

    if map_open:
        if event.physical_keycode in [KEY_F1, KEY_ESCAPE]:
            close_world_map()

        get_viewport().set_input_as_handled()
        return

    if event.physical_keycode != KEY_F1:
        return

    if desktop.desktop_open or inventory.inventory_open:
        return

    if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
        return

    open_world_map()
    get_viewport().set_input_as_handled()


func open_world_map() -> void:
    if map_open or full_map == null:
        return

    previous_mouse_mode = Input.mouse_mode
    previous_player_controls = player.controls_enabled

    previous_drone_mode_for_map = (
        controls.current_mode == controls.ControlMode.DRONE
    )

    map_open = true

    player.set_controls_enabled(false)
    drone.set_controls_enabled(false)

    controls.set_process_unhandled_key_input(false)

    controls.camera_manager.set_process_unhandled_key_input(
        false
    )

    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    full_map.open_map()

    print("[WorldMap] Opened")


func close_world_map() -> void:
    if not map_open:
        return

    map_open = false

    full_map.hide()

    player.set_controls_enabled(previous_player_controls)

    drone.set_controls_enabled(
        previous_drone_mode_for_map
    )

    controls.set_process_unhandled_key_input(true)

    controls.camera_manager.set_process_unhandled_key_input(
        previous_drone_mode_for_map
    )

    Input.mouse_mode = previous_mouse_mode

    print("[WorldMap] Closed")


func create_message_notification() -> void:
    message_notification = MessageNotification.new()

    add_child(message_notification)

    message_notification.set_anchors_and_offsets_preset(
        Control.PRESET_TOP_RIGHT
    )

    message_notification.offset_left = -360
    message_notification.offset_right = -24
    message_notification.offset_top = 48
    message_notification.offset_bottom = 48

    mission_service.get_message_service().message_received.connect(
        on_world_message_received
    )


func on_world_message_received(id: String) -> void:
    if desktop.desktop_open:
        return

    if not id.begins_with("mission-02:location-update"):
        return

    var message: Dictionary = (
        mission_service.get_message_service().get_message(id)
    )

    message_notification.display_message(message)


func update_mission_02_waypoint(mission: Mission) -> void:
    var station := get_node_or_null(
        "../SubwayStation"
    ) as Node3D

    if station == null:
        return

    var arrival = mission.get_objective(
        Mission02.REACH_STATION
    )

    var recovery = mission.get_objective(
        Mission02.RECOVER_USB
    )

    if arrival == null or recovery == null:
        return

    var target_id: String
    var target_title: String
    var target_position: Vector3
    var target_type = MissionWaypoint.Type.MISSION_TARGET

    if not arrival.is_completed():
        target_id = "subway_station"
        target_title = "Estação Central"

        target_position = station.to_global(
            Vector3(0, 0.2, -7.0)
        )

    elif not recovery.is_completed():
        if waypoint != null:
            clear_operation_waypoint()

        return

    else:
        target_id = "residence"
        target_title = "Residência"

        target_position = (
            residence.global_position
            + Vector3(0, 0, 6)
        )

        target_type = MissionWaypoint.Type.RETURN_POINT

    if (
        waypoint == null
        or waypoint.waypoint_id != target_id
        or waypoint.position.distance_to(target_position) > 1.0
    ):
        waypoint = MissionWaypoint.new(
            target_id,
            target_title,
            target_position,
            target_type
        )

        minimap.set_destination(target_position)

        route_elapsed = ROUTE_UPDATE_INTERVAL
