extends RefCounted

const Mission = preload(
    "res://scripts/missions/mission.gd"
)

const MissionObjective = preload(
    "res://scripts/missions/mission_objective.gd"
)

const MISSION_ID: String = "night_reconnaissance"
const REWARD: int = 500

const RECORD_FACADE: String = "record_facade"
const RECORD_OFFICE: String = "record_office"
const RECORD_ROOFTOP: String = "record_rooftop"
const RECORD_SIDE_ENTRANCE: String = "record_side_entrance"

const RECOVER_WIFI: String = "recover_wifi"
const RECOVER_SERVER: String = "recover_server"
const RECOVER_ACCESS_FILE: String = "recover_access_file"


static func create() -> Mission:
    var mission := Mission.new(
        MISSION_ID,
        "Reconhecimento noturno",
        (
            "Preciso de registros visuais e informações digitais "
            + "de um edifício comercial. Utilize seu drone para "
            + "coletar os dados solicitados. Não será necessário "
            + "entrar na instalação. Envie tudo assim que terminar."
        ),
        "Anônimo",
        REWARD
    )

    mission.add_objective(
        MissionObjective.new(
            RECORD_FACADE,
            "Gravar a fachada principal",
            "Registre a fachada principal durante 10 segundos.",
            MissionObjective.Type.RECORDING,
            10.0
        )
    )

    mission.add_objective(
        MissionObjective.new(
            RECORD_OFFICE,
            "Gravar a sala iluminada",
            "Localize a sala iluminada e grave durante 15 segundos.",
            MissionObjective.Type.RECORDING,
            15.0
        )
    )

    mission.add_objective(
        MissionObjective.new(
            RECORD_ROOFTOP,
            "Gravar a cobertura",
            "Registre a cobertura durante 10 segundos.",
            MissionObjective.Type.RECORDING,
            10.0
        )
    )

    mission.add_objective(
        MissionObjective.new(
            RECORD_SIDE_ENTRANCE,
            "Gravar a entrada lateral",
            "Registre a entrada lateral durante 10 segundos.",
            MissionObjective.Type.RECORDING,
            10.0
        )
    )

    var wifi := MissionObjective.new(
        RECOVER_WIFI,
        "Obter a senha da rede Wi-Fi",
        "Localize o ponto de acesso e conclua a operação virtual.",
        MissionObjective.Type.NETWORK_ACCESS,
        20.0
    )

    mission.add_objective(wifi)

    var server := MissionObjective.new(
        RECOVER_SERVER,
        "Obter a senha do servidor",
        "Localize o servidor virtual e obtenha suas credenciais.",
        MissionObjective.Type.SERVER_ACCESS,
        30.0
    )

    server.add_dependency(RECOVER_WIFI)

    mission.add_objective(server)

    var access_file := MissionObjective.new(
        RECOVER_ACCESS_FILE,
        "Recuperar o arquivo de acesso",
        "Recupere o arquivo solicitado pelo contratante.",
        MissionObjective.Type.FILE_RECOVERY,
        15.0
    )

    access_file.add_dependency(RECOVER_SERVER)

    mission.add_objective(access_file)

    return mission
