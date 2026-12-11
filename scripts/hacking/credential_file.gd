extends RefCounted

const FORMAT_VERSION: int = 1
const FILE_EXTENSION: String = ".cred"

var _network_id: String
var _network_name: String
var _capture_id: String
var _capture_night: int
var _credential: String


func _init(
    network_id: String,
    network_name: String,
    capture_id: String,
    capture_night: int
) -> void:
    _network_id = network_id.strip_edges()
    _network_name = network_name.strip_edges()
    _capture_id = capture_id.strip_edges()
    _capture_night = capture_night

    var seed := "%s:%s:%d" % [
        _network_id,
        _capture_id,
        _capture_night
    ]

    _credential = (
        "SIM-" + seed.sha256_text().substr(0, 12).to_upper()
    )


func is_valid() -> bool:
    return (
        not _network_id.is_empty()
        and not _network_name.is_empty()
        and _capture_id.is_valid_identifier()
        and _capture_night >= 2
    )


func get_filename() -> String:
    var filename := ""

    for character in _network_name.to_lower():
        if character in "abcdefghijklmnopqrstuvwxyz0123456789-_":
            filename += character
        else:
            filename += "_"

    return filename + FILE_EXTENSION


func get_information() -> Dictionary:
    return {
        "format": "virtual_credential",
        "version": FORMAT_VERSION,
        "capture_id": _capture_id,
        "network_id": _network_id,
        "network_name": _network_name,
        "capture_night": _capture_night,
        "credential": _credential,
        "source": "JohnHacked",
        "simulated": true
    }


func serialize() -> String:
    if not is_valid():
        return ""

    return JSON.stringify(
        get_information(),
        "    "
    )


func get_size() -> int:
    return serialize().to_utf8_buffer().size()


func matches_content(content: String) -> bool:
    return (
        is_valid()
        and content == serialize()
    )
