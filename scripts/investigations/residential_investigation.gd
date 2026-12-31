extends Node
## Gameplay simulation only. No real network connections.
const BoardStorage = preload("res://scripts/storage/drone_storage.gd")
const Case = preload("res://scripts/investigations/residential_case.gd")
signal state_changed
signal residence_alerted(location_id: String, detection_count: int)
const Suspicion = preload("res://scripts/investigations/residential_suspicion.gd")
var suspicion := Suspicion.new("residence_a")
var suspicion_timer: Timer
const AlertSound = preload("res://scripts/investigations/residential_alert_sound.gd")
var intrusion_audio: AudioStreamPlayer3D
var intrusion_alert_count := 0
enum State { READY, MONITORING, CAPTURED, TRANSFERRED, INTERRUPTED }
const INTERVAL := 0.25
const DURATION := 5.0
const MIN_SIGNAL := Case.MIN_DISCOVERY_SIGNAL
const DESTINATION := "/home/player/Downloads/" + Case.FILENAME

var state: State = State.READY
var drone: Node
var network_service: Node
var storage
var timer: Timer
var elapsed := 0.0
var error := ""
var session_open := false
var active_device := ""
var captured_devices: Dictionary = {}
var player: Node3D
var inventory: Node
var esp32_storage := BoardStorage.new()
var session_source := ""
var active_source := ""
var completed_source := ""

func configure(drone_node: Node, service: Node, drone_storage, player_node: Node3D = null, player_inventory: Node = null) -> void:
	drone = drone_node
	network_service = service
	storage = drone_storage
	player = player_node
	inventory = player_inventory

func _ready() -> void:
	timer = Timer.new()
	timer.name = "ResidentialCaptureTimer"
	timer.wait_time = INTERVAL
	timer.timeout.connect(_capture_tick)
	add_child(timer)
	suspicion_timer = Timer.new()
	suspicion_timer.name = "ResidentialSuspicionTimer"
	suspicion_timer.wait_time = 1.0
	suspicion_timer.timeout.connect(_suspicion_tick)
	add_child(suspicion_timer)

func _storage_for(source: String):
	if source == "esp32":
		return esp32_storage
	return storage if source == "drone" else null

func _observer(source: String) -> Node3D:
	if source == "esp32":
		if is_instance_valid(player) and is_instance_valid(inventory) and bool(inventory.call("has_equipment", "board-001")):
			return player
	elif source == "drone" and is_instance_valid(drone) and not bool(drone.call("is_stored")):
		if drone.has_method("get_aircraft_status") and str(drone.call("get_aircraft_status")).to_upper() == "DESTROYED":
			return null
		return drone as Node3D
	return null

func get_conditions(source: String = "drone") -> Dictionary:
	_sync_suspicion()
	var risk := suspicion.snapshot(Time.get_ticks_msec())
	if not bool(risk["blocked"]) and error in ["Atividade suspeita detectada. Conexão encerrada.", "Moradores alertados. Aguarde o fim do bloqueio."]:
		error = ""
	var strength := 0.0
	var registered := false
	var network_name := ""
	var observer := _observer(source)
	var available := is_instance_valid(observer)
	if is_instance_valid(network_service) and available:
		var registry = network_service.call("get_registry")
		if registry != null and bool(network_service.get("initialized")):
			var router = registry.get_device(Case.ROUTER_ID)
			if router != null:
				registered = router.is_operational()
				strength = router.get_signal_strength(observer.global_position)
				network_name = str(router.network_name)
	var unlocked := Case.discovery_unlocked()
	return {"detected": registered and strength > 0.0, "signal": strength, "deployed": available, "network_name": network_name, "valid": registered and available and strength >= MIN_SIGNAL and Case.can_access_network() and not bool(risk["blocked"]) and (not bool(risk["alerting"]) or (session_open and session_source == source)), "suspicion": risk, "investigation_unlocked": unlocked, "investigation_status": "" if unlocked else Case.discovery_message(), "vulnerability": str(Case.network_security()["label"]) if unlocked else ""}

func connect_network(source: String = "drone") -> bool:
	if state in [State.MONITORING, State.CAPTURED, State.TRANSFERRED]:
		return false
	if has_network_session(source):
		return true
	_sync_suspicion()
	if suspicion.alerting:
		return false
	_end_residential_session("switch")
	var conditions := get_conditions(source)
	session_open = bool(conditions["valid"]) and suspicion.begin(Time.get_ticks_msec())
	session_source = source if session_open else ""
	if session_open:
		error = ""
		suspicion_timer.start()
		get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, "investigation_case_hud", "on_residential_connected", "residence_a")
	elif bool(conditions["suspicion"]["blocked"]):
		error = "Moradores alertados. Aguarde o fim do bloqueio."
	elif not Case.discovery_unlocked():
		error = Case.discovery_message()
	elif not Case.can_access_network():
		error = "Rede virtual protegida."
	else:
		error = "Sinal insuficiente ou equipamento indisponível."
	return session_open

func has_network_session(source: String) -> bool:
	if not session_open or session_source != source:
		return false
	if not get_conditions(source)["valid"]:
		_end_residential_session("lost")
		return false
	return session_open and session_source == source

func get_devices(source: String = "drone") -> Array[Dictionary]:
	var devices: Array[Dictionary] = []
	if not has_network_session(source):
		return devices
	var registry = network_service.call("get_registry")
	devices = Case.discover_devices(registry)
	for device in devices:
		device["captured"] = captured_devices.has(device["id"])
	return devices

func start_capture(device_id: String, source: String = "drone") -> bool:
	if not Case.discovery_unlocked():
		error = Case.discovery_message()
		return false
	if not Case.is_accessible_device(device_id):
		error = "Dispositivo protegido ou indisponível."
		return false
	if state != State.READY and state != State.INTERRUPTED:
		return false
	if captured_devices.has(device_id) or not has_network_session(source) or _storage_for(source) == null:
		return false
	var allowed := false
	for device in get_devices(source):
		if device["id"] == device_id and bool(device.get("accessible", false)):
			allowed = true
	if not allowed:
		error = "Dispositivo virtual indisponível."
		return false
	active_device = device_id
	active_source = source
	state = State.MONITORING
	elapsed = 0.0
	error = ""
	timer.start()
	state_changed.emit()
	return true

func _capture_tick() -> void:
	if state != State.MONITORING:
		timer.stop()
		return
	if not get_conditions(active_source)["valid"]:
		_end_residential_session("lost")
		if state == State.MONITORING:
			interrupt("Sinal perdido ou equipamento indisponível.")
		return
	var available := false
	for device in get_devices(active_source):
		if device["id"] == active_device and bool(device.get("accessible", false)):
			available = true
	if not available:
		interrupt("Dispositivo desconectado.")
		return
	elapsed += INTERVAL
	if elapsed < DURATION:
		return
	var evidence := Case.device_evidence(active_device)
	if evidence.is_empty():
		interrupt("Dados virtuais indisponíveis.")
		return
	# The captured device is recorded only after its operation succeeds.
	var complete := captured_devices.size() == 1
	if complete:
		var target_storage = _storage_for(active_source)
		if target_storage == null:
			interrupt("Armazenamento indisponível.")
			return
		var content := Case.dossier()
		if content.is_empty():
			interrupt("Arquivo virtual indisponível.")
			return
		if target_storage.has_file(Case.FILENAME):
			var existing: Dictionary = target_storage.read_file(Case.FILENAME)
			if not existing.get("success", false) or existing.get("content", "") != content:
				interrupt("Conflito de arquivo no equipamento.")
				return
		elif not target_storage.write_file(Case.FILENAME, content):
			interrupt("Falha ao gravar no equipamento.")
			return
	captured_devices[active_device] = evidence
	if complete:
		completed_source = active_source
	print("[ResidenceA] Device captured: ", active_device)
	active_device = ""
	active_source = ""
	timer.stop()
	state = State.CAPTURED if complete else State.READY
	if complete:
		_end_residential_session()
	state_changed.emit()

func interrupt(reason: String = "Cancelado.") -> void:
	if state != State.MONITORING:
		return
	timer.stop()
	active_device = ""
	active_source = ""
	state = State.INTERRUPTED
	error = reason
	state_changed.emit()

func has_capture(source: String = "drone") -> bool:
	var target_storage = _storage_for(source)
	return state == State.CAPTURED and completed_source == source and target_storage != null and target_storage.has_file(Case.FILENAME)

func transfer(filesystem, connected: bool, source: String = "drone") -> Dictionary:
	if not connected:
		return {"success": false, "error": "Conecte o equipamento via USB."}
	if source == "drone" and (not is_instance_valid(drone) or not bool(drone.call("is_stored"))):
		return {"success": false, "error": "Recupere o drone antes da transferência."}
	if source == "esp32" and (not is_instance_valid(inventory) or not bool(inventory.call("has_equipment", "board-001"))):
		return {"success": false, "error": "ESP32 fora do inventário."}
	if not has_capture(source) or filesystem == null:
		return {"success": false, "error": "Nenhum pacote disponível."}
	var target_storage = _storage_for(source)
	var file: Dictionary = target_storage.read_file(Case.FILENAME)
	if not file.get("success", false) or file.get("content", "") != Case.dossier():
		return {"success": false, "error": "Pacote virtual inválido."}
	if not filesystem.is_directory("/home/player/Downloads"):
		return {"success": false, "error": "Pasta Downloads indisponível."}
	if filesystem.exists(DESTINATION):
		return {"success": false, "error": "Arquivo já existente em Downloads."}
	if not filesystem.write_file(DESTINATION, file["content"]):
		return {"success": false, "error": "Falha na transferência."}
	state = State.TRANSFERRED
	state_changed.emit()
	print("[ResidenceA] Evidence transferred: ", DESTINATION)
	return {"success": true, "path": DESTINATION}

# Nogueira device scanner V2

# Selective explorer; isolated from legacy dossier capture and corporate missions.
const ExplorerCatalog = preload("res://scripts/investigations/residential_explorer_catalog.gd")

func can_explore_device(device_id: String, source: String) -> bool:
	if state != State.READY and state != State.INTERRUPTED:
		return false
	for device in get_devices(source):
		if device["id"] == device_id and bool(device.get("accessible", false)):
			return _storage_for(source) != null
	return false

func explorer_files(device_id: String, source: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not can_explore_device(device_id, source):
		return result
	var target = _storage_for(source)
	for item in ExplorerCatalog.files_for(device_id):
		var key := "residence_a_" + str(item["id"]) + ".txt"
		result.append({"id": item["id"], "folder": item["folder"], "name": item["name"], "size_bytes": str(item["content"]).to_utf8_buffer().size(), "copied": target.has_file(key)})
	return result

func copy_explorer_files(device_id: String, source: String, ids: Array) -> Dictionary:
	if not can_explore_device(device_id, source):
		return {"copied": [], "failed": ids.duplicate(), "error": "Conexão indisponível."}
	var target = _storage_for(source)
	var allowed := {}
	for item in ExplorerCatalog.files_for(device_id):
		allowed[item["id"]] = item
	var copied: Array[String] = []
	var failed: Array[String] = []
	for raw_id in ids:
		var id := str(raw_id)
		if not allowed.has(id):
			failed.append(id)
			continue
		if id in copied or id in failed:
			continue
		var key := "residence_a_" + id + ".txt"
		var body := str(allowed[id]["content"])
		if target.has_file(key):
			var old: Dictionary = target.read_file(key)
			if bool(old.get("success", false)) and str(old.get("content", "")) == body:
				copied.append(id)
			else:
				failed.append(id)
		elif target.write_file(key, body):
			copied.append(id)
		else:
			failed.append(id)
	return {"copied": copied, "failed": failed, "error": "" if failed.is_empty() else "Alguns arquivos não foram copiados."}

func disconnect_explorer(source: String) -> void:
	if session_source == source and state != State.MONITORING:
		_end_residential_session()

# Residential explorer UI V1

# Read-only preview of one catalog record. Listing files does not return their bodies.
func read_explorer_file(device_id: String, source: String, file_id: String) -> Dictionary:
	if not can_explore_device(device_id, source):
		return {"success": false, "error": "Conexão ou dispositivo indisponível."}
	for item in ExplorerCatalog.files_for(device_id):
		if str(item["id"]) == file_id:
			return {"success": true, "id": file_id, "name": item["name"], "content": str(item["content"])}
	return {"success": false, "error": "Arquivo não encontrado neste dispositivo."}

# Rastro file viewer V1


# Shared residential session, independent of UI and equipment.
func _sync_suspicion() -> void:
	var was_alerting := suspicion.alerting
	if suspicion.update(Time.get_ticks_msec()):
		_play_residential_alert()
		residence_alerted.emit("residence_a", suspicion.detections)
	if not was_alerting or suspicion.alerting:
		return
	var had_session := session_open
	session_open = false
	session_source = ""
	if is_instance_valid(suspicion_timer):
		suspicion_timer.stop()
	error = "Atividade suspeita detectada. Conexão encerrada."
	if had_session:
		_notify_residential_disconnected("detected")
	if state == State.MONITORING:
		interrupt(error)
	else:
		state_changed.emit()

func _end_residential_session(reason: String = "disconnected") -> void:
	_sync_suspicion()
	var had_session := session_open
	suspicion.active = false
	session_open = false
	session_source = ""
	if is_instance_valid(suspicion_timer) and not suspicion.alerting:
		suspicion_timer.stop()
	if had_session and reason != "switch" and state not in [State.CAPTURED, State.TRANSFERRED]:
		_notify_residential_disconnected(reason)

func _suspicion_tick() -> void:
	if not session_open:
		_sync_suspicion()
		if not suspicion.alerting:
			suspicion_timer.stop()
		return
	var conditions := get_conditions(session_source)
	if session_open and not bool(conditions["valid"]):
		_end_residential_session("lost")
		error = "Sinal perdido ou equipamento indisponível."
		if state == State.MONITORING:
			interrupt(error)
		else:
			state_changed.emit()
# Residential suspicion V1

# A world-space sound, anchored to the existing Nogueira audio location.
func _play_residential_alert() -> void:
	intrusion_alert_count += 1
	var origin := get_tree().get_first_node_in_group("residence_a_intro_audio") as Node3D
	var point := Vector3.ZERO
	if is_instance_valid(origin):
		point = origin.global_position
	elif is_instance_valid(network_service):
		var registry = network_service.call("get_registry")
		if registry == null:
			return
		var router = registry.get_device(Case.ROUTER_ID)
		if router == null:
			return
		point = router.world_position
	else:
		return
	if not is_instance_valid(intrusion_audio):
		intrusion_audio = AudioStreamPlayer3D.new()
		intrusion_audio.name = "ResidentialIntrusionAlert"
		intrusion_audio.stream = AlertSound.create_stream()
		intrusion_audio.unit_size = 3.0
		intrusion_audio.max_distance = 15.0
		intrusion_audio.volume_db = -5.0
		add_child(intrusion_audio)
	intrusion_audio.global_position = point
	intrusion_audio.play()
# Residential intrusion alert V1


# Existing captured files remain on their respective virtual equipment.
# This path intentionally does not require a live residential connection.
const RASTRO_DOWNLOADS := "/home/player/Downloads/CasaDosNogueira"
const RASTRO_DEVICE_FOLDERS := {
	Case.PHONE_ID: "Celular_de_Eduardo",
	Case.PC_ID: "Computador_da_familia"
}

func _rastro_usb_can_transfer(source: String, connected: bool) -> bool:
	if not connected:
		return false
	if source == "drone":
		return is_instance_valid(drone) and bool(drone.call("is_stored"))
	if source == "esp32":
		return is_instance_valid(inventory) and bool(inventory.call("has_equipment", "board-001"))
	return false

func _rastro_safe_component(value: String) -> bool:
	return not value.is_empty() and value not in [".", ".."] and value.get_file() == value and not value.contains("\\")

func _rastro_destination_status(filesystem, path: String, content: String) -> String:
	if filesystem == null or not filesystem.exists(path):
		return "pending"
	if filesystem.is_directory(path) or (filesystem.has_method("is_protected_file") and filesystem.is_protected_file(path)):
		return "conflict"
	return "downloaded" if str(filesystem.read_file(path)) == content else "conflict"

func _rastro_collected_entries(source: String, filesystem = null) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var target = _storage_for(source)
	if target == null:
		return result
	# Catalog supplies metadata only; content always comes from local tool storage.
	# No case discovery/access check: collected files can be moved after a case closes.
	for device in RASTRO_DEVICE_FOLDERS:
		for row in ExplorerCatalog.FILES.get(device, []):
			var id := str(row[0])
			var folder := str(row[1])
			var filename := str(row[2])
			if not _rastro_safe_component(id) or not _rastro_safe_component(folder) or not _rastro_safe_component(filename):
				continue
			var key := "residence_a_" + id + ".txt"
			if not target.has_file(key):
				continue
			var file: Dictionary = target.read_file(key)
			if not bool(file.get("success", false)):
				continue
			var content := str(file.get("content", ""))
			var path := RASTRO_DOWNLOADS.path_join(RASTRO_DEVICE_FOLDERS[device]).path_join(folder).path_join(filename)
			var status := _rastro_destination_status(filesystem, path, content)
			result.append({"id": id, "device": device, "folder": folder, "name": filename, "path": path, "content": content, "status": status})
	return result

func list_collected_files(source: String, filesystem = null) -> Array[Dictionary]:
	var result := _rastro_collected_entries(source, filesystem)
	for item in result:
		item.erase("content")
	return result

func _rastro_ensure_folders(filesystem, path: String) -> bool:
	var downloads := "/home/player/Downloads"
	if not filesystem.is_directory(downloads) or not path.begins_with(downloads + "/"):
		return false
	var current := downloads
	var relative := path.get_base_dir().substr(downloads.length() + 1)
	for folder in relative.split("/", false):
		if not _rastro_safe_component(folder):
			return false
		current = current.path_join(folder)
		if filesystem.is_directory(current):
			continue
		if filesystem.exists(current) or not filesystem.make_directory(current):
			return false
	return true

func transfer_collected_files(filesystem, connected: bool, source: String) -> Dictionary:
	var transferred: Array[String] = []
	var paths: Array[String] = []
	var already: Array[String] = []
	var failed: Array[String] = []
	var result := {"success": false, "transferred": transferred, "paths": paths, "already": already, "failed": failed, "error": ""}
	if not _rastro_usb_can_transfer(source, connected):
		result["error"] = "Conecte o equipamento via USB e mantenha-o no inventário."
		return result
	if filesystem == null or not filesystem.is_directory("/home/player/Downloads"):
		result["error"] = "Pasta Downloads indisponível."
		return result
	var entries := _rastro_collected_entries(source, filesystem)
	if entries.is_empty():
		result["error"] = "Nenhum arquivo coletado neste equipamento."
		return result
	for item in entries:
		var id := str(item["id"])
		var path := str(item["path"])
		var content := str(item["content"])
		# Recheck each destination immediately before writing, never overwrite.
		match _rastro_destination_status(filesystem, path, content):
			"downloaded":
				already.append(id)
				continue
			"conflict":
				failed.append(id)
				continue
		if not _rastro_ensure_folders(filesystem, path) or filesystem.exists(path) or not filesystem.write_file(path, content):
			failed.append(id)
			continue
		transferred.append(id)
		paths.append(path)
	result["success"] = failed.is_empty()
	if not failed.is_empty():
		result["error"] = "Alguns arquivos não foram transferidos. Verifique conflitos em Downloads."
	# Keep copied files on the tool. Neither legacy mission state nor suspicion changes.
	return result
# Rastro selective USB transfer V1

func _notify_residential_disconnected(reason: String) -> void:
	get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, "investigation_case_hud", "on_residential_disconnected", "residence_a", reason)
# Investigation case HUD V1
