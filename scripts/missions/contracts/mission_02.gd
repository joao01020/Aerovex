extends RefCounted

const Mission = preload(
    "res://scripts/missions/mission.gd"
)

const MissionObjective = preload(
    "res://scripts/missions/mission_objective.gd"
)

const MISSION_ID: String = "mission_02"
const REWARD: int = 300000

const REACH_STATION: String = "reach_station"
const RECOVER_USB: String = "recover_usb"
const TRANSFER_FILE: String = "transfer_file"

const HINT_DELAY: float = 60.0

const HINT_MESSAGE: String = (
    "Recebi uma atualização.\n\n"
    + "O pendrive pode estar próximo às máquinas "
    + "de bilhetes.\n\n"
    + "Verifique aquela região."
)


static func create() -> Mission:
    var mission := Mission.new(
        MISSION_ID,
        "Operação 02",
        (
            "Tenho outro serviço para você.\n\n"
            + "Preciso que recupere um pendrive que foi "
            + "deixado na Estação Central. Ainda não tenho "
            + "a localização exata do dispositivo.\n\n"
            + "A estação possui câmeras de segurança. "
            + "Seja discreto.\n\n"
            + "Espero profissionalismo da sua parte. "
            + "Não tente acessar ou analisar o conteúdo "
            + "do pendrive. Apenas recupere o dispositivo "
            + "e me envie os arquivos.\n\n"
            + "Aguardo seu retorno."
        ),
        "Anônimo",
        REWARD,
        (
            "Tenho outro serviço para você. "
            + "Preciso que recupere um dispositivo. "
            + "Confira os detalhes nas mensagens."
        )
    )

    var objectives := [
        [
            REACH_STATION,
            "Ir até a Estação Central",
            "Vá pessoalmente até a estação de metrô."
        ],
        [
            RECOVER_USB,
            "Localizar o pendrive",
            "Procure o dispositivo na estação."
        ],
        [
            TRANSFER_FILE,
            "Transferir os arquivos",
            "Retorne para casa e conecte o pendrive "
            + "ao computador."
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
