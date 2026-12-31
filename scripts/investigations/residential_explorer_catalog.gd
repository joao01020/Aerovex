extends RefCounted
## File names and neutral samples are fictional. Actual evidence stays in the existing case.
const Case = preload("res://scripts/investigations/residential_case.gd")
const FOLDERS = ["Mensagens", "Fotografias", "Documentos", "Downloads"]
const FILES = {
    "residence_a_phone": [
        ["phone_clara", "Mensagens", "Conversa_Clara.txt", "A01", ""],
        ["phone_marina", "Mensagens", "Conversa_Marina.txt", "", "Marina: Você comprou pão?\nEduardo: Comprei."],
        ["phone_work", "Mensagens", "Grupo_Trabalho.txt", "", "Reunião confirmada para amanhã, às 9h."],
        ["phone_img01", "Fotografias", "IMG_024_metadados.txt", "", "Registro: fotografia de paisagem. Imagem não disponível."],
        ["phone_img02", "Fotografias", "IMG_032_metadados.txt", "", "Registro: fotografia de rua. Imagem não disponível."],
        ["phone_doc01", "Documentos", "Lista_de_compras.txt", "", "Pão, café, leite."],
        ["phone_download01", "Downloads", "Cardapio.txt", "", "Arquivo de cardápio."],
        ["phone_archive", "Downloads", "Mensagem_recuperada.txt", "A03", ""]
    ],
    "residence_a_computer": [
        ["pc_mail", "Mensagens", "Avisos.txt", "", "Lembrete: atualização de cadastro."],
        ["pc_photo", "Fotografias", "IMG_017_metadados.txt", "A04", ""],
        ["pc_agenda", "Documentos", "Agenda.txt", "A02", ""],
        ["pc_list", "Documentos", "Compras.txt", "", "Material de limpeza e itens da casa."],
        ["pc_download", "Downloads", "Notas.txt", "", "Anotações diversas."]
    ]
}

static func files_for(device_id: String) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    if not Case.is_accessible_device(device_id):
        return result
    var evidence := {}
    for item in Case.device_evidence(device_id):
        evidence[str(item.get("id", ""))] = str(item.get("content", ""))
    for item in FILES.get(device_id, []):
        var data: String = item[4]
        if not str(item[3]).is_empty():
            if not evidence.has(item[3]):
                continue
            data = evidence[item[3]]
        result.append({"id": item[0], "folder": item[1], "name": item[2], "content": data})
    return result
