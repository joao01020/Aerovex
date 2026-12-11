extends RefCounted

const Mission = preload(
    "res://scripts/missions/mission.gd"
)

const MissionObjective = preload(
    "res://scripts/missions/mission_objective.gd"
)

const MISSION_ID: String = "night_reconnaissance"
const REWARD: int = 500

const POSITION_DRONE: String = "position_drone"
const START_MONITORING: String = "start_monitoring"
const CAPTURE_CREDENTIAL: String = "capture_credential"
const RECOVER_DRONE: String = "recover_drone"
const TRANSFER_FILE: String = "transfer_file"


static func create() -> Mission:
    var mission := Mission.new(
        MISSION_ID,
        "Acesso silencioso",
        (
            "Preciso que você obtenha uma credencial "
            + "da rede corporativa. Utilize seu drone "
            + "para realizar o monitoramento e envie "
            + "o arquivo recuperado."
        ),
        "Anônimo",
        REWARD
    )

    var objectives := [
        [
            POSITION_DRONE,
            "Posicionar o drone no telhado",
            "Pouse na cobertura e desligue os motores."
        ],
        [
            START_MONITORING,
            "Iniciar o monitoramento",
            "Utilize o JohnHacked para iniciar a operação."
        ],
        [
            CAPTURE_CREDENTIAL,
            "Capturar a credencial na próxima noite",
            "Retorne à residência e durma."
        ],
        [
            RECOVER_DRONE,
            "Recuperar o drone",
            "Recupere o equipamento com o arquivo capturado."
        ],
        [
            TRANSFER_FILE,
            "Transferir o arquivo para o computador",
            "Conecte o drone e transfira a credencial."
        ]
    ]

    var previous_id: String = ""

    for entry in objectives:
        var objective := MissionObjective.new(
            entry[0],
            entry[1],
            entry[2],
            MissionObjective.Type.CUSTOM,
            1.0
        )

        if not previous_id.is_empty():
            objective.add_dependency(previous_id)

        mission.add_objective(objective)

        previous_id = entry[0]

    return mission
