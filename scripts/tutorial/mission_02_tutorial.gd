extends RefCounted

enum Step {
    INACTIVE,
    OPEN_DEVICES,
    SELECT_USB,
    CONNECT_USB,
    TRANSFER_FILE,
    OPEN_CONTRACTS,
    SELECT_CONTRACT,
    SUBMIT_CONTRACT
}


static func get_instruction(step: int) -> Dictionary:
    match step:
        Step.OPEN_DEVICES:
            return {
                "title": "Abra o aplicativo Dispositivos.",
                "description": "Localize o pendrive recuperado."
            }

        Step.SELECT_USB:
            return {
                "title": "Selecione o pendrive.",
                "description": "Clique no dispositivo USB."
            }

        Step.CONNECT_USB:
            return {
                "title": "Conecte o pendrive.",
                "description": "Utilize o botão Conectar."
            }

        Step.TRANSFER_FILE:
            return {
                "title": "Transfira o arquivo.",
                "description": "Não tente acessar seu conteúdo."
            }

        Step.OPEN_CONTRACTS:
            return {
                "title": "Abra o aplicativo Contratos.",
                "description": "Prepare a entrega do arquivo."
            }

        Step.SELECT_CONTRACT:
            return {
                "title": "Selecione o contrato.",
                "description": "Localize a operação atual."
            }

        Step.SUBMIT_CONTRACT:
            return {
                "title": "Entregue o arquivo.",
                "description": "Envie os dados ao contratante."
            }

    return {}
