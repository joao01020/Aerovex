extends RefCounted

const Mission = preload(
    "res://scripts/missions/mission.gd"
)

const MissionObjective = preload(
    "res://scripts/missions/mission_objective.gd"
)

const MISSION_ID: String = "mission_03"
const REWARD: int = 0

const DEEP_SCAN: String = "deep_scan"
const REVIEW_REPORT: String = "review_report"
const REVIEW_ACTIVITY: String = "review_activity"
const IDENTIFY_FILE: String = "identify_file"
const QUARANTINE_FILE: String = "quarantine_file"
const READ_BUYER_MESSAGE: String = "read_buyer_message"


static func create() -> Mission:
    var mission := Mission.new(
        MISSION_ID,
        "Investigação digital",
        (
            "O sistema de segurança bloqueou uma ameaça "
            + "de origem desconhecida.\n\n"
            + "Investigue as atividades recentes, "
            + "identifique o arquivo responsável e "
            + "proteja seu computador."
        ),
        "Investigação pessoal",
        REWARD,
        "Descubra a origem da ameaça detectada."
    )

    var objectives := [
        [
            DEEP_SCAN,
            "Iniciar análise profunda",
            "Use o aplicativo Segurança para investigar a ameaça."
        ],
        [
            REVIEW_REPORT,
            "Consultar relatório de segurança",
            "Examine os detalhes da ameaça bloqueada."
        ],
        [
            REVIEW_ACTIVITY,
            "Investigar atividades recentes",
            "Verifique os registros de atividade do computador."
        ],
        [
            IDENTIFY_FILE,
            "Identificar o arquivo malicioso",
            "Analise as evidências encontradas."
        ],
        [
            QUARANTINE_FILE,
            "Colocar o arquivo em quarentena",
            "Isole o arquivo responsável pela ameaça."
        ],
        [
            READ_BUYER_MESSAGE,
            "Verificar nova mensagem",
            "Abra o aplicativo Mensagens e leia a mensagem recebida."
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
