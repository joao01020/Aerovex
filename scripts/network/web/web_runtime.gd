extends RefCounted

const VirtualWebService = preload(
    "res://scripts/network/web/virtual_web_service.gd"
)

const AuthenticationService = preload(
    "res://scripts/network/web/authentication_service.gd"
)

const CCTV_ADDRESS := "10.20.0.10"
const CCTV_SERVER_ID := "cctv-server-001"

const RecordingStorage = preload(
    "res://scripts/network/web/recording_storage.gd"
)

var recordings := RecordingStorage.new()

var registry := VirtualWebService.new()
var authentication := AuthenticationService.new()

var initialized: bool = false


func initialize() -> bool:
    if initialized:
        return true

    if not registry.register_server(
        CCTV_ADDRESS,
        {
            "id": CCTV_SERVER_ID,
            "name": "CCTV-SRV-01",
            "title": "Monitoramento urbano",
            "type": "surveillance",
            "authentication_required": true
        }
    ):
        return false

    if not authentication.register_account(
        CCTV_SERVER_ID,
        "admin",
        "cctv-demo-42"
    ):
        registry.unregister_server(CCTV_ADDRESS)
        return false

    initialized = true

    return true
