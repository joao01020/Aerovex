extends RefCounted

const WebRuntime = preload(
    "res://scripts/network/web/web_runtime.gd"
)


static func create(incident_id: String) -> Dictionary:
    return {
        "id": "security-incident:" + incident_id,
        "sender": "Anônimo",
        "subject": "Operação comprometida",
        "body": (
            "Consegui localizar o servidor de vigilância "
            + "e descobrir o nome de usuário, "
            + "mas não consegui obter a senha.\n\n"
            + "Utilize o Brute para descobrir a senha. "
            + "Assim que conseguir acesso, localize a câmera "
            + "que registrou sua atividade "
            + "e apague a gravação original.\n\n"
            + "Não podemos continuar a operação "
            + "enquanto essa gravação existir."
        ),
        "username": "admin",
        "link": "http://" + WebRuntime.CCTV_ADDRESS
    }
