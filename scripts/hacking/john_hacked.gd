extends RefCounted

const PROGRAM_ID: String = "john_hacked"
const DISPLAY_NAME: String = "Vigia"
const VERSION: String = "0.1.0"

const DESCRIPTION: String = (
    "Monitoramento de redes sem fio"
)

const INTRODUCTION: String = (
    "Redes sem fio podem ser imitadas por redes falsas. "
    + "Esse conceito é conhecido como Evil Twin.\n\n"
    + "Nesta operação simulada, o programa monitora "
    + "a atividade de uma rede virtual e recupera "
    + "uma credencial fictícia.\n\n"
    + "Posicione o drone no telhado do edifício, "
    + "inicie a operação e retorne na próxima noite."
)


static func get_information() -> Dictionary:
    return {
        "id": PROGRAM_ID,
        "name": DISPLAY_NAME,
        "version": VERSION,
        "description": DESCRIPTION,
        "introduction": INTRODUCTION
    }

# Aerovex terminal design V1
