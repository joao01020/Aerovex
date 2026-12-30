extends RefCounted

signal completed
enum Step { ARM, TAKEOFF, MOVE, ROTATE, ALTITUDE, CAMERA, SECURITY, CONSEQUENCES, EXIT_DRONE }
var active := false
var step := Step.ARM
var reference := Vector3.ZERO
var heading := 0.0
var climbed := false
var peak := 0.0
var elapsed := 0.0

func start() -> void:
    active = true
    step = Step.ARM
    elapsed = 0.0
    climbed = false

func instruction() -> Dictionary:
    match step:
        Step.ARM:
            return {"title": "Arme os motores.", "description": "Pressione F para preparar o drone."}
        Step.TAKEOFF:
            return {"title": "Decole.", "description": "Mantenha Espaço pressionado para subir."}
        Step.MOVE:
            return {"title": "Movimente o drone.", "description": "Utilize W, A, S e D para se deslocar."}
        Step.ROTATE:
            return {"title": "Controle a direção.", "description": "Utilize Q e E para girar o drone."}
        Step.ALTITUDE:
            return {"title": "Controle a altitude.", "description": "Espaço para subir e Shift para descer."}
        Step.CAMERA:
            return {"title": "Alterne a câmera.", "description": "Pressione C para mudar a perspectiva."}
        Step.SECURITY:
            return {"title": "Observe as câmeras de segurança.", "description": "Fique atento aos marcadores no minimapa."}
        Step.CONSEQUENCES:
            return {"title": "Suas ações têm consequências.", "description": "Evite ser detectado durante as operações."}
        Step.EXIT_DRONE:
            return {"title": "Retorne ao personagem.", "description": "Pouse em segurança e pressione V para sair do drone."}
    return {}

func drone_exited() -> void:
    # Only finish when the player reaches the final instruction and exits.
    if not active or step != Step.EXIT_DRONE:
        return
    active = false
    completed.emit()

func camera_changed() -> void:
    if active and step == Step.CAMERA:
        step = Step.SECURITY
        elapsed = 0.0

func update(drone, delta: float) -> void:
    if not active or drone.is_stored() or not drone.controls_enabled or drone.reset_requested:
        return
    var status: String = drone.get_aircraft_status()
    if status == "DESTROYED":
        return
    var position: Vector3 = drone.global_position
    if step in [Step.SECURITY, Step.CONSEQUENCES]:
        if drone.is_flying():
            elapsed += delta
            if elapsed >= 6.0:
                elapsed = 0.0
                if step == Step.SECURITY:
                    step = Step.CONSEQUENCES
                else:
                    step = Step.EXIT_DRONE
        return
    match step:
        Step.ARM:
            if status in ["ARMED", "FLYING"]:
                reference = position
                step = Step.TAKEOFF
        Step.TAKEOFF:
            if drone.is_flying() and position.y >= reference.y + 1.0:
                reference = position
                step = Step.MOVE
        Step.MOVE:
            if drone.is_flying() and Vector2(position.x - reference.x, position.z - reference.z).length_squared() >= 4.0:
                heading = drone.global_rotation.y
                step = Step.ROTATE
        Step.ROTATE:
            if drone.is_flying() and absf(angle_difference(heading, drone.global_rotation.y)) >= deg_to_rad(30.0):
                reference = position
                climbed = false
                peak = position.y
                step = Step.ALTITUDE
        Step.ALTITUDE:
            if drone.is_flying():
                if not climbed and position.y >= reference.y + 1.0:
                    climbed = true
                    peak = position.y
                elif climbed:
                    peak = maxf(peak, position.y)
                    if peak - position.y >= 1.0:
                        step = Step.CAMERA
