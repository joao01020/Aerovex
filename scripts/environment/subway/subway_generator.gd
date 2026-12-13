extends Node3D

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
var culling_enabled := false
var portal_culling_enabled := false



func _ready() -> void:
    var entrance := Entrance.new()
    entrance.name = "Entrance"
    add_child(entrance)

    hall = TicketHall.new()
    hall.name = "TicketHall"
    add_child(hall)

    platform = Platform.new()
    platform.name = "Platform"
    add_child(platform)

    culling_enabled = (
        "--enable-subway-culling" in OS.get_cmdline_user_args()
    )

    portal_culling_enabled = (
        "--enable-subway-portal-culling" in OS.get_cmdline_user_args()
    )

    culling_enabled = culling_enabled or portal_culling_enabled

    if portal_culling_enabled:
        print("[SubwayCulling] Portal mode enabled")

    set_process(culling_enabled)

    if culling_enabled:
        process_mode = Node.PROCESS_MODE_ALWAYS
        print("[SubwayCulling] Enabled")

    print("[Subway] Central station initialized.")


func _process(_delta: float) -> void:
    var camera := get_viewport().get_camera_3d()

    if camera == null:
        set_interiors_visible(true)
        return

    var location := to_local(camera.global_position)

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
