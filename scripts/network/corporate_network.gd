extends RefCounted

const NetworkRegistry = preload(
    "res://scripts/network/network_registry.gd"
)

const VirtualRouter = preload(
    "res://scripts/network/virtual_router.gd"
)

const VirtualServer = preload(
    "res://scripts/network/virtual_server.gd"
)

const ROUTER_ID: String = "corp-router-001"
const SERVER_ID: String = "corp-server-001"

const NETWORK_NAME: String = "CORP-NET-01"
const SERVER_NAME: String = "CORP-SRV-01"

const ROUTER_OFFSET := Vector3(0, 16.2, -4.5)
const SERVER_OFFSET := Vector3(2.0, 16.2, -2.0)

const SIGNAL_RANGE: float = 10.0
const MINIMUM_SIGNAL: float = 0.4
const MAX_VERTICAL_OFFSET: float = 1.8

const TARGET_FILENAME: String = "system.hurtip"

const SYSTEM_CONTENT: String = (
    'Create system = "AEROVEX"\n'
    + 'Create status = "ACTIVE"\n'
    + 'view(system)\n'
    + 'view(status)\n'
)


static func install(
    registry: NetworkRegistry,
    building_transform: Transform3D
) -> bool:
    if registry == null:
        return false

    if not building_transform.is_finite():
        return false

    if registry.has_device(ROUTER_ID):
        return false

    if registry.has_device(SERVER_ID):
        return false

    var router := VirtualRouter.new(
        ROUTER_ID,
        NETWORK_NAME,
        building_transform * ROUTER_OFFSET,
        SIGNAL_RANGE,
        VirtualRouter.SecurityLevel.STANDARD
    )

    var server := VirtualServer.new(
        SERVER_ID,
        SERVER_NAME,
        building_transform * SERVER_OFFSET,
        ROUTER_ID
    )

    if not server.add_file(
        TARGET_FILENAME,
        SYSTEM_CONTENT
    ):
        return false

    if not server.add_file(
        "config.dat",
        "system=active\naccess=restricted\n"
    ):
        return false

    if not server.add_file(
        "access.log",
        "Corporate system initialized.\n"
    ):
        return false

    if not registry.register_device(router):
        return false

    if not registry.register_device(server):
        registry.remove_device(ROUTER_ID)
        return false

    if not registry.connect_devices(
        ROUTER_ID,
        SERVER_ID
    ):
        registry.remove_device(SERVER_ID)
        registry.remove_device(ROUTER_ID)
        return false

    return true


static func can_access(
    registry: NetworkRegistry,
    observer_position: Vector3
) -> bool:
    if registry == null:
        return false

    if not observer_position.is_finite():
        return false

    var router := registry.get_device(
        ROUTER_ID
    ) as VirtualRouter

    if router == null:
        return false

    var vertical_offset := absf(
        observer_position.y
        - router.world_position.y
    )

    if vertical_offset > MAX_VERTICAL_OFFSET:
        return false

    return router.can_access(
        observer_position,
        MINIMUM_SIGNAL
    )
