extends RefCounted

const Router = preload("res://scripts/network/virtual_router.gd")
const Device = preload("res://scripts/network/virtual_device.gd")
const Registry = preload("res://scripts/network/network_registry.gd")
const DATA := "res://data/investigations/residence_a.json"
const ROUTER_ID := "residence_a_router"
const PHONE_ID := "residence_a_phone"
const PC_ID := "residence_a_computer"
const FILENAME := "residence_a_evidence.txt"

static func load_case() -> Dictionary:
	if not FileAccess.file_exists(DATA):
		return {}
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if value is Dictionary:
		return value
	return {}

static func install(registry: Registry) -> bool:
	if registry.has_device(ROUTER_ID):
		return registry.has_device(PHONE_ID) and registry.has_device(PC_ID) and registry.has_device(MARINA_PHONE_ID)
	var data := load_case()
	var coords: Variant = data.get("router_position", [])
	if not coords is Array or coords.size() != 3:
		return false
	var position := Vector3(float(coords[0]), float(coords[1]), float(coords[2]))
	if not position.is_finite():
		return false
	var router := Router.new(ROUTER_ID, str(data.get("ssid", "Casa_017")), position, 18.0, Router.SecurityLevel.STANDARD)
	var phone := Device.new(PHONE_ID, "Celular de Eduardo", Device.DeviceType.GENERIC, position, 18.0)
	var pc := Device.new(PC_ID, "Computador da família", Device.DeviceType.COMPUTER, position, 18.0)
	var marina_phone := Device.new(MARINA_PHONE_ID, "Celular de Marina", Device.DeviceType.GENERIC, position, 18.0)
	var registered: Array[String] = []
	for device in [router, phone, pc, marina_phone]:
		if not registry.register_device(device):
			for id in registered:
				registry.remove_device(id)
			return false
		registered.append(device.device_id)
	if not registry.connect_devices(ROUTER_ID, PHONE_ID) or not registry.connect_devices(ROUTER_ID, PC_ID) or not registry.connect_devices(ROUTER_ID, MARINA_PHONE_ID):
		registry.remove_device(PHONE_ID)
		registry.remove_device(PC_ID)
		registry.remove_device(MARINA_PHONE_ID)
		registry.remove_device(ROUTER_ID)
		return false
	return true

static func dossier() -> String:
	var data := load_case()
	var evidence: Variant = data.get("evidence", [])
	if not evidence is Array or evidence.is_empty():
		return ""
	var lines := PackedStringArray(["ARQUIVO DE INVESTIGAÇÃO", "Caso A — Vida dupla", "", "Moradores: " + str(data.get("residents", "")), ""])
	for item in evidence:
		if not item is Dictionary:
			continue
		lines.append("[%s] %s" % [item.get("id", ""), item.get("title", "")])
		lines.append(str(item.get("source", "")))
		lines.append(str(item.get("content", "")))
		lines.append("")
	return "\n".join(lines)

static func device_evidence(device_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not is_accessible_device(device_id):
		return result
	var data := load_case()
	for item in data.get("evidence", []):
		if item is Dictionary and item.get("device_id", "") == device_id:
			result.append(item.duplicate(true))
	return result

# Stable fictional metadata, shared by both scanners and the terminal.
const MARINA_PHONE_ID := "residence_a_marina_phone"
const DEVICE_DIRECTORY := {
	PHONE_ID: {"ip": "192.168.1.104", "security": "vulnerable"},
	PC_ID: {"ip": "192.168.1.108", "security": "vulnerable"},
	MARINA_PHONE_ID: {"ip": "192.168.1.112", "security": "protected"}
}
# These gameplay profiles are independent of the Wi-Fi encryption enum.
# Non-vulnerable profiles are reserved and fail closed until implemented.
const NETWORK_PROFILES := {
	"vulnerable": {"label": "Vulnerável", "basic_access": true},
	"intermediate": {"label": "Intermediária", "basic_access": false},
	"secure": {"label": "Protegida", "basic_access": false},
	"trap": {"label": "Protegida", "basic_access": false}
}
const NETWORK_PROFILE := "vulnerable"
const MIN_DISCOVERY_SIGNAL := 0.4
const MarkerState = preload("res://scripts/investigations/investigation_marker_state.gd")

static func discovery_unlocked() -> bool:
	return MarkerState.nogueira_discovery_unlocked()

static func discovery_message() -> String:
	return "Investigação encerrada" if MarkerState.is_finished("residence_a") else "Continue a investigação na residência"

static func network_security() -> Dictionary:
	return NETWORK_PROFILES.get(NETWORK_PROFILE, NETWORK_PROFILES["secure"])

static func can_access_network() -> bool:
	return discovery_unlocked() and bool(network_security().get("basic_access", false))

static func is_accessible_device(device_id: String) -> bool:
	var info: Dictionary = DEVICE_DIRECTORY.get(device_id, {})
	return can_access_network() and not info.is_empty() and info.get("security") == "vulnerable"

static func discover_devices(registry: Registry) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if not can_access_network() or registry == null:
		return results
	var router := registry.get_device(ROUTER_ID) as Router
	if router == null or not router.is_operational():
		return results
	for id in [PHONE_ID, PC_ID, MARINA_PHONE_ID]:
		if not router.has_connected_device(id):
			continue
		var device := registry.get_device(id)
		if device == null or not device.is_operational():
			continue
		var info: Dictionary = DEVICE_DIRECTORY[id]
		results.append({
			"id": id, "name": device.display_name, "ip": info["ip"],
			"security": info["security"], "accessible": is_accessible_device(id)
		})
	return results

# Nogueira device scanner V2
