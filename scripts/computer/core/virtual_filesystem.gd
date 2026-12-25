extends RefCounted

signal changed

const HOME := "/home/player"

var directories: Dictionary = {
    "/": true,
    "/home": true,
    "/home/player": true,
    "/home/player/Documents": true,
    "/home/player/Downloads": true,
    "/home/player/Projects": true,
    "/home/player/Desktop": true,
    "/etc": true,
    "/tmp": true,
    "/var": true,
    "/dev": true
}

var files: Dictionary = {}
var protected_files: Dictionary = {}
var _quarantined_files: Dictionary = {}


func normalize(path: String, cwd: String = HOME) -> String:
    if path == "~":
        path = HOME
    elif path.begins_with("~/"):
        path = HOME + path.substr(1)

    if not path.begins_with("/"):
        path = cwd.path_join(path)

    var parts: Array[String] = []

    for part in path.split("/", false):
        if part == ".":
            continue

        if part == "..":
            if not parts.is_empty():
                parts.pop_back()
            continue

        parts.append(part)

    return "/" + "/".join(parts)


func is_directory(path: String) -> bool:
    return directories.has(normalize(path))


func is_file(path: String) -> bool:
    return files.has(normalize(path))


func list_directory(path: String) -> PackedStringArray:
    path = normalize(path)

    var entries := PackedStringArray()

    if not directories.has(path):
        return entries

    for directory in directories.keys():
        if directory == "/":
            continue

        if directory.get_base_dir() == path:
            entries.append(directory.get_file() + "/")

    for file in files.keys():
        if file.get_base_dir() == path:
            entries.append(file.get_file())

    entries.sort()

    return entries


func make_directory(path: String) -> bool:
    path = normalize(path)

    if directories.has(path) or files.has(path):
        return false

    if not directories.has(path.get_base_dir()):
        return false

    directories[path] = true
    changed.emit()

    return true


func write_file(path: String, content: String) -> bool:
    if is_protected_file(path):
        return false

    path = normalize(path)

    if directories.has(path):
        return false

    if not directories.has(path.get_base_dir()):
        return false

    files[path] = content
    changed.emit()

    return true


func read_file(path: String) -> String:
    if is_protected_file(path):
        return "Arquivo criptografado. Visualização indisponível."

    return str(files.get(normalize(path), ""))


func remove_file(path: String) -> bool:
    if is_protected_file(path):
        return false

    path = normalize(path)

    if not files.has(path):
        return false

    files.erase(path)
    changed.emit()

    return true


func exists(path: String) -> bool:
    return is_file(path) or is_directory(path)


func copy_file(source: String, destination: String) -> bool:
    if is_protected_file(source):
        return false

    source = normalize(source)
    destination = normalize(destination)

    if not files.has(source):
        return false

    if exists(destination):
        return false

    return write_file(destination, read_file(source))


func move_file(source: String, destination: String) -> bool:
    if is_protected_file(source):
        return false

    source = normalize(source)
    destination = normalize(destination)

    if not files.has(source):
        return false

    if exists(destination):
        return false

    if not directories.has(destination.get_base_dir()):
        return false

    files[destination] = files[source]
    files.erase(source)

    changed.emit()

    return true


func rename_file(path: String, new_name: String) -> bool:
    path = normalize(path)
    new_name = new_name.strip_edges()

    if new_name.is_empty():
        return false

    if new_name == "." or new_name == "..":
        return false

    if new_name.contains("/") or new_name.contains("\\"):
        return false

    var destination := path.get_base_dir().path_join(new_name)

    return move_file(path, destination)


func is_protected_file(path: String) -> bool:
    return protected_files.has(normalize(path))


func write_protected_file(path: String, content: String) -> bool:
    path = normalize(path)

    if exists(path):
        return false

    if not directories.has(path.get_base_dir()):
        return false

    files[path] = content
    protected_files[path] = true

    changed.emit()

    return true


func remove_protected_file(path: String) -> bool:
    path = normalize(path)

    if not is_protected_file(path):
        return false

    protected_files.erase(path)
    files.erase(path)

    changed.emit()

    return true


func quarantine_protected_file(path: String) -> bool:
    path = normalize(path)

    if not files.has(path):
        return false

    if not protected_files.has(path):
        return false

    if _quarantined_files.has(path):
        return false

    _quarantined_files[path] = files[path]

    files.erase(path)
    protected_files.erase(path)

    changed.emit()

    return true


func is_quarantined_file(path: String) -> bool:
    return _quarantined_files.has(normalize(path))
