extends RefCounted

const HOME := "aero://home"

const SITES := {
    "aero://tech": {
        "title": "TechNet",
        "description": "Documentação técnica e eletrônica",
        "content": "Explore componentes, sensores e sistemas embarcados."
    },
    "aero://developer": {
        "title": "Developer",
        "description": "Programação e desenvolvimento",
        "content": "Bibliotecas, exemplos de código e ferramentas."
    },
    "aero://market": {
        "title": "Market",
        "description": "Componentes e equipamentos",
        "content": "Catálogo de componentes eletrônicos e drones."
    },
    "aero://news": {
        "title": "World News",
        "description": "Notícias e tecnologia",
        "content": "Acompanhe os acontecimentos do mundo."
    }
}

const DOWNLOADS := {
    "drone-guide.txt": "Guia de operação do drone.\nVerifique os motores antes do voo.",
    "example.hurtip": "view(123)\n"
}


func normalize(address: String) -> String:
    address = address.strip_edges().to_lower()

    if address.is_empty():
        return HOME

    if not address.contains("://"):
        address = "aero://" + address

    return address.trim_suffix("/")


func get_page(address: String) -> Dictionary:
    address = normalize(address)

    if address == HOME:
        return {
            "title": "Network",
            "description": "Explore a rede virtual."
        }

    return SITES.get(address, {}).duplicate(true)


func search(query: String) -> PackedStringArray:
    var results := PackedStringArray()

    query = query.strip_edges().to_lower()

    for address in SITES:
        var site: Dictionary = SITES[address]

        var searchable: String = (
            str(address) + " "
            + str(site["title"]) + " "
            + str(site["description"]) + " "
            + str(site["content"])
        ).to_lower()

        if query.is_empty() or searchable.contains(query):
            results.append(address)

    return results


func download(filename: String, filesystem) -> bool:
    if not DOWNLOADS.has(filename):
        return false

    var path := "/home/player/Downloads/" + filename

    if filesystem.is_file(path):
        return false

    return filesystem.write_file(
        path, DOWNLOADS[filename]
    )
