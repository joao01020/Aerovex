extends RefCounted

const APPLICATIONS := [
    {"id": "contracts", "name": "Contratos"},
    {"id": "store", "name": "Loja"},
    {"id": "finance", "name": "Finanças"},
    {"id": "terminal", "name": "Terminal"},
    {"id": "devices", "name": "Dispositivos"},
    {"id": "files", "name": "Arquivos"},
    {"id": "browser", "name": "Navegador"},
    {"id": "messages", "name": "Mensagens"},
    {"id": "security", "name": "Segurança"},
    {"id": "settings", "name": "Configurações"},
    {"id": "brute", "name": "Brute"}
]


static func get_icon(id: String) -> Texture2D:
    return load(
        "res://assets/computer/icons/" + id + ".svg"
    ) as Texture2D
