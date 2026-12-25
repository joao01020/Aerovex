extends Node

const RETRY_INTERVAL: float = 3.0

var process_id: int = -1
var elapsed: float = 0.0


func _ready() -> void:
    start_bridge()


func start_bridge() -> void:
    if process_id > 0:
        if OS.is_process_running(process_id):
            return

    var python := OS.get_environment("HOME").path_join(
        ".platformio/penv/bin/python"
    )

    var bridge := ProjectSettings.globalize_path(
        "res://firmware/controller/tools/bridge.py"
    )

    if not FileAccess.file_exists(python):
        push_warning("[Hardware] Python nao encontrado.")
        return

    if not FileAccess.file_exists(bridge):
        push_warning("[Hardware] Bridge nao encontrado.")
        return

    process_id = OS.create_process(
        python,
        PackedStringArray([bridge]),
        false
    )

    if process_id <= 0:
        push_warning("[Hardware] Falha ao iniciar bridge.")
        return

    print("[Hardware] Bridge iniciado. PID: ", process_id)


func _process(delta: float) -> void:
    elapsed += delta

    if elapsed < RETRY_INTERVAL:
        return

    elapsed = 0.0

    if process_id > 0:
        if OS.is_process_running(process_id):
            return

    process_id = -1
    start_bridge()


func stop_bridge() -> void:
    if process_id > 0:
        if OS.is_process_running(process_id):
            OS.kill(process_id)

    process_id = -1


func _exit_tree() -> void:
    stop_bridge()
