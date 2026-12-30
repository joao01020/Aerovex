extends Node

const RETRY_INTERVAL: float = 10.0

var process_id: int = -1
var elapsed: float = 0.0
var last_start_error: String = ""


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
        report_start_failure("[Hardware] Python nao encontrado.")
        return

    if not FileAccess.file_exists(bridge):
        report_start_failure("[Hardware] Bridge nao encontrado.")
        return

    process_id = OS.create_process(
        python,
        PackedStringArray([
            bridge,
            "--parent-pid",
            str(OS.get_process_id())
        ]),
        false
    )

    if process_id <= 0:
        report_start_failure("[Hardware] Falha ao iniciar bridge.")
        return

    last_start_error = ""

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


func report_start_failure(message: String) -> void:
    if message == last_start_error:
        return

    last_start_error = message
    push_warning(message)
