extends RefCounted

var filesystem
var atmosphere

var cwd: String = "/home/player"


func _init(fs, world_atmosphere) -> void:
    filesystem = fs
    atmosphere = world_atmosphere


func get_prompt() -> String:
    var display_path := cwd

    if cwd == "/home/player":
        display_path = "~"
    elif cwd.begins_with("/home/player/"):
        display_path = "~" + cwd.substr(12)

    return "player@localhost:" + display_path + "$"


func execute(line: String) -> String:
    var parts := line.strip_edges().split(" ", false)

    if parts.is_empty():
        return ""

    var command := parts[0]
    var argument := ""

    if parts.size() > 1:
        argument = parts[1]

    var path: String = filesystem.normalize(argument, cwd)

    match command:
        "help":
            return (
                "Comandos disponíveis:\n"
                + "help ls pwd cd mkdir touch cat\n"
                + "write rm echo whoami hostname date clear"
            )

        "pwd":
            return cwd

        "whoami":
            return "player"

        "hostname":
            return "localhost"

        "date":
            return atmosphere.get_world_time()

        "ls":
            if not filesystem.is_directory(path):
                return "ls: diretório não encontrado"

            return "    ".join(
                filesystem.list_directory(path)
            )

        "cd":
            if argument.is_empty():
                cwd = "/home/player"
                return ""

            if not filesystem.is_directory(path):
                return "cd: diretório não encontrado"

            cwd = path
            return ""

        "mkdir":
            if argument.is_empty():
                return "Uso: mkdir <diretório>"

            if filesystem.make_directory(path):
                return ""

            return "mkdir: não foi possível criar"

        "touch":
            if argument.is_empty():
                return "Uso: touch <arquivo>"

            if filesystem.is_file(path):
                return ""

            if filesystem.write_file(path, ""):
                return ""

            return "touch: não foi possível criar"

        "cat":
            if not filesystem.is_file(path):
                return "cat: arquivo não encontrado"

            return filesystem.read_file(path)

        "write":
            if parts.size() < 3:
                return "Uso: write <arquivo> <texto>"

            var content := " ".join(parts.slice(2))

            if filesystem.write_file(path, content):
                return ""

            return "write: não foi possível escrever"

        "rm":
            if filesystem.remove_file(path):
                return ""

            return "rm: arquivo não encontrado"

        "echo":
            return " ".join(parts.slice(1))

        "clear":
            return ""

        _:
            return "Comando não encontrado: " + command
