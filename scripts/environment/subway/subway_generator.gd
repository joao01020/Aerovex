extends Node3D

const SubwaySurveillance = preload(
    "res://scripts/environment/subway/subway_surveillance.gd"
)

var subway_surveillance: SubwaySurveillance

const USBDrive = preload(
    "res://scripts/environment/mission_items/usb_drive.gd"
)

var mission_usb: USBDrive

const Entrance = preload(
    "res://scripts/environment/subway/subway_entrance.gd"
)

const TicketHall = preload(
    "res://scripts/environment/subway/ticket_hall.gd"
)

const Platform = preload(
    "res://scripts/environment/subway/subway_platform.gd"
)

const ENTRANCE_CENTER := Vector2(0.0, -2.0)
const SHOW_RADIUS := 24.0
const HIDE_RADIUS := 30.0
const SHOW_HEIGHT := 12.0
const HIDE_HEIGHT := 16.0
const UNDERGROUND_HEIGHT := -0.2

const PORTAL_SHOW_MARGIN := 4.0
const PORTAL_HIDE_MARGIN := 6.0
const PORTAL_SHOW_HEIGHT := 4.0
const PORTAL_HIDE_HEIGHT := 6.0

const Layout = preload(
    "res://scripts/environment/subway/subway_layout.gd"
)


var hall: Node3D
var platform: Node3D
var interiors_visible := true

var exterior_culling_enabled := (
    "--preview-subway-exterior-culling"
    in OS.get_cmdline_user_args()
)

var exterior_hidden := false
var exterior_visibility: Dictionary = {}
var culling_enabled := false
var portal_culling_enabled := false

signal startup_station_finished
var startup_station_complete := false
var startup_incremental := false

func _startup_yield() -> void:
    if startup_incremental:
        await get_tree().process_frame



func _ready() -> void:
    var startup := get_node_or_null("/root/StartupController")
    startup_incremental = startup != null and bool(startup.call("use_incremental_startup"))
    set_process(false)
    add_to_group("subway_acoustic_zone")

    var entrance := Entrance.new()
    entrance.name = "Entrance"
    add_child(entrance)
    await _startup_yield()

    register_rafael_spawn()
    await _startup_yield()

    hall = TicketHall.new()
    hall.name = "TicketHall"
    add_child(hall)
    await _startup_yield()

    # Roberto security guard.
    var roberto_scene := load(
        "res://scenes/npcs/npc_roberto.tscn"
    ) as PackedScene

    if roberto_scene != null:
        var roberto := roberto_scene.instantiate() as Node3D

        roberto.position = Vector3(2.25, -4.0, 4.0)
        roberto.rotation.y = PI

        hall.add_child(roberto)

        print("[NPC] Roberto placed beside ticket counter.")

    await _startup_yield()
    platform = Platform.new()
    platform.name = "Platform"
    add_child(platform)
    await _startup_yield()

    create_mission_usb()
    if startup_incremental:
        var missions := get_node_or_null("../MissionService")
        if missions != null:
            missions.call("synchronize_mission_usb")

    call_deferred("initialize_surveillance")

    culling_enabled = (
        "--disable-subway-culling" not in OS.get_cmdline_user_args()
    )

    portal_culling_enabled = (
        "--disable-subway-portal-culling" not in OS.get_cmdline_user_args()
        and "--disable-subway-culling" not in OS.get_cmdline_user_args()
    )

    culling_enabled = culling_enabled or portal_culling_enabled

    if portal_culling_enabled:
        print("[SubwayCulling] Portal mode enabled")

    set_process(culling_enabled)

    if culling_enabled:
        process_mode = Node.PROCESS_MODE_ALWAYS
        print("[SubwayCulling] Enabled")

    call_deferred("_initialize_station_announcements")

    print("[Subway] Central station initialized.")
    if startup_incremental:
        # Let the station's deferred camera/audio setup complete first.
        await _startup_yield()
    startup_station_complete = true
    startup_station_finished.emit()


func _process(_delta: float) -> void:
    var camera := get_viewport().get_camera_3d()

    if camera == null:
        restore_exterior()
        set_interiors_visible(true)
        return

    var location := to_local(camera.global_position)

    if exterior_culling_enabled:
        update_exterior_visibility(camera, location)

    if portal_culling_enabled:
        update_portal_visibility(location)
        return


    var horizontal_distance := Vector2(
        location.x,
        location.z
    ).distance_to(ENTRANCE_CENTER)

    var radius := HIDE_RADIUS if interiors_visible else SHOW_RADIUS
    var height := HIDE_HEIGHT if interiors_visible else SHOW_HEIGHT

    var underground := location.y <= UNDERGROUND_HEIGHT

    var near_entrance := (
        horizontal_distance <= radius
        and location.y <= height
    )

    set_interiors_visible(underground or near_entrance)


func set_interiors_visible(value: bool) -> void:
    if interiors_visible == value:
        return

    interiors_visible = value
    hall.visible = value
    platform.visible = value

    print("[SubwayCulling] Interiors visible: ", value)


func update_portal_visibility(location: Vector3) -> void:
    var margin := (
        PORTAL_HIDE_MARGIN
        if interiors_visible
        else PORTAL_SHOW_MARGIN
    )

    var height := (
        PORTAL_HIDE_HEIGHT
        if interiors_visible
        else PORTAL_SHOW_HEIGHT
    )

    var entrance_area := Layout.entrance_rect().grow(margin)

    var near_portal := (
        entrance_area.has_point(Vector2(location.x, location.z))
        and location.y <= height
    )

    var underground := location.y <= UNDERGROUND_HEIGHT

    set_interiors_visible(underground or near_portal)


func create_mission_usb() -> void:
    var inventory := get_node_or_null(
        "../PlayerInventory"
    )

    if inventory == null:
        return

    mission_usb = USBDrive.new()
    mission_usb.name = "MissionUSB"

    mission_usb.configure(inventory)

    mission_usb.position = Vector3(
        -2.4, -3.993, 4.8
    )

    hall.add_child(mission_usb)

    mission_usb.hide()
    mission_usb.set_collection_enabled(false)

    mission_usb.collision_layer = 0
    mission_usb.collision_mask = 0

    print("[Subway] Mission USB initialized.")

    if "--test-mission-usb" in OS.get_cmdline_user_args():
        set_mission_usb_available(true)
        print("[MissionUSB] Test mode enabled.")



func set_mission_usb_available(enabled: bool) -> void:
    if "--test-mission-usb" in OS.get_cmdline_user_args():
        enabled = true

    if not is_instance_valid(mission_usb):
        return

    mission_usb.visible = enabled
    mission_usb.set_collection_enabled(enabled)

    mission_usb.set_deferred(
        "collision_layer",
        1 if enabled else 0
    )


func initialize_surveillance() -> void:
    if is_instance_valid(subway_surveillance):
        return

    var generator := get_node_or_null(
        "../SurveillanceGenerator"
    )

    if not is_instance_valid(generator):
        return

    var service = generator.get_surveillance()

    if not is_instance_valid(service):
        return

    subway_surveillance = SubwaySurveillance.new()
    subway_surveillance.name = "SubwaySurveillance"

    add_child(subway_surveillance)

    subway_surveillance.initialize(self, service)


func contains_player_position(world_position: Vector3) -> bool:
    var location := to_local(world_position)

    var inside_hall: bool = (
        absf(location.x) <= 6.0
        and location.z >= 2.0
        and location.z <= 12.0
        and location.y >= -4.5
        and location.y <= -0.6
    )

    var inside_corridor: bool = (
        absf(location.x) <= 1.8
        and location.z >= 12.0
        and location.z <= 22.0
        and location.y >= -9.5
        and location.y <= -0.6
    )

    var inside_platform: bool = (
        absf(location.x) <= 4.0
        and location.z >= 22.0
        and location.z <= 62.0
        and location.y >= -9.5
        and location.y <= -5.0
    )

    return inside_hall or inside_corridor or inside_platform


func register_rafael_spawn() -> void:
    if has_node("RafaelSpawnPoint"):
        return

    var marker := Marker3D.new()
    marker.name = "RafaelSpawnPoint"

    marker.position = Vector3(
        2.40,
        Layout.SURFACE_HEIGHT,
        -4.80
    )

    marker.rotation.y = PI * 0.5

    add_child(marker)

    var packed := load(
        "res://scenes/npcs/npc_rafael.tscn"
    ) as PackedScene

    if packed == null:
        push_error("[NPC] Rafael scene could not be loaded.")
        return

    var rafael := packed.instantiate() as CharacterBody3D

    rafael.name = "Rafael"
    rafael.transform = marker.transform

    add_child(rafael)

    print("[NPC] Rafael permanently placed: ", rafael.global_position)



func _initialize_station_announcements() -> void:
    if has_node("StationAnnouncements"):
        return

    var announcements := Node3D.new()
    announcements.name = "StationAnnouncements"

    announcements.set_script(
        preload(
            "res://scripts/environment/subway/station_announcements.gd"
        )
    )

    add_child(announcements)


# Hide exterior visuals only inside the enclosed platform.
func update_exterior_visibility(
    camera: Camera3D,
    location: Vector3
) -> void:
    var startup := get_node_or_null("/root/StartupController")

    if (
        camera.name == "WarmupCamera"
        or (startup != null and bool(startup.get("is_loading")))
    ):
        restore_exterior()
        return

    # Hysteresis prevents repeated visibility changes at boundaries.
    var inside := (
        absf(location.x) <= (4.2 if exterior_hidden else 3.8)
        and location.y >= -9.5
        and location.y <= -5.5
        and location.z >= (25.0 if exterior_hidden else 28.0)
        and location.z <= 60.0
    )

    if inside and not exterior_hidden:
        hide_exterior()
    elif not inside and exterior_hidden:
        restore_exterior()


func hide_exterior() -> void:
    exterior_visibility.clear()

    for node_name in [
        "City",
        "Terrain",
        "Railway",
        "Streetlights"
    ]:
        var visual_root := get_node_or_null(
            "../" + node_name
        ) as Node3D

        if not is_instance_valid(visual_root):
            continue

        exterior_visibility[visual_root.get_instance_id()] = (
            visual_root.visible
        )

        visual_root.hide()

    exterior_hidden = true

    print(
        "[SubwayExterior] Hidden groups: ",
        exterior_visibility.size()
    )


func restore_exterior() -> void:
    if not exterior_hidden:
        return

    for identifier in exterior_visibility:
        var visual_root := instance_from_id(identifier) as Node3D

        if is_instance_valid(visual_root):
            visual_root.visible = exterior_visibility[identifier]

    exterior_visibility.clear()
    exterior_hidden = false

    print("[SubwayExterior] Exterior restored")


func _exit_tree() -> void:
    restore_exterior()
