import json
import struct
import copy
import shutil
import os

from pathlib import Path

path = Path(
    "assets/models/npcs/camila/npc_camila.glb"
)

backup = Path.home() / "npc_camila_before_hair_fix.glb"

if not backup.exists():
    shutil.copy2(path, backup)

raw = path.read_bytes()

magic, version, length = struct.unpack_from(
    "<4sII",
    raw,
    0
)

assert magic == b"glTF"
assert version == 2
assert length == len(raw)

# Read GLB chunks
chunks = []
offset = 12

while offset < len(raw):

    size, chunk_type = struct.unpack_from(
        "<II",
        raw,
        offset
    )

    offset += 8

    chunks.append((
        chunk_type,
        raw[offset:offset + size]
    ))

    offset += size

JSON_CHUNK = 0x4E4F534A

json_index = next(
    i
    for i, chunk in enumerate(chunks)
    if chunk[0] == JSON_CHUNK
)

data = json.loads(chunks[json_index][1])

materials = data.get("materials", [])
meshes = data.get("meshes", [])

# Detect hair meshes
hair_meshes = set()

def is_hair(name):

    name = (
        name.lower()
        .replace("_", "")
        .replace(".", "")
    )

    return "daisyhair" in name

for index, mesh in enumerate(meshes):

    if is_hair(mesh.get("name", "")):
        hair_meshes.add(index)

for node in data.get("nodes", []):

    if "mesh" in node and is_hair(
        node.get("name", "")
    ):
        hair_meshes.add(node["mesh"])

assert hair_meshes, "Hair mesh not found"

fixed_materials = {}

for index in sorted(hair_meshes):

    mesh = meshes[index]

    print("[HAIR MESH]", mesh.get("name"))

    for primitive in mesh["primitives"]:

        if "material" not in primitive:
            continue

        original_index = primitive["material"]

        if original_index not in fixed_materials:

            original = materials[original_index]

            fixed = copy.deepcopy(original)

            name = fixed.get("name", "Hair")

            if not name.endswith("__CamilaHairFix"):

                fixed["name"] = (
                    name + "__CamilaHairFix"
                )

            fixed["doubleSided"] = True

            # Same alpha correction used for Rafael
            if fixed.get("alphaMode") in (
                "BLEND",
                "MASK"
            ):

                fixed["alphaMode"] = "MASK"
                fixed["alphaCutoff"] = 0.15

            if name.endswith("__CamilaHairFix"):

                materials[original_index] = fixed
                fixed_index = original_index

            else:

                fixed_index = len(materials)
                materials.append(fixed)

            fixed_materials[original_index] = fixed_index

            print("[MATERIAL]", fixed["name"])
            print("[DOUBLE SIDED]", fixed["doubleSided"])
            print("[ALPHA MODE]", fixed.get("alphaMode", "OPAQUE"))
            print("[ALPHA CUTOFF]", fixed.get("alphaCutoff"))

        primitive["material"] = fixed_materials[
            original_index
        ]

assert fixed_materials, "No hair materials corrected"

# Preserve animations
assert len(data.get("animations", [])) == 1
assert data["animations"][0]["name"] == "SittingIdle"

# Rebuild GLB without changing binary data
encoded = json.dumps(
    data,
    separators=(",", ":"),
    ensure_ascii=False
).encode("utf-8")

encoded += b" " * ((-len(encoded)) % 4)

chunks[json_index] = (
    JSON_CHUNK,
    encoded
)

payload = b"".join(
    struct.pack("<II", len(chunk), chunk_type)
    + chunk
    for chunk_type, chunk in chunks
)

header = struct.pack(
    "<4sII",
    b"glTF",
    2,
    12 + len(payload)
)

temporary = path.with_suffix(".tmp.glb")

temporary.write_bytes(header + payload)

os.replace(temporary, path)

print("\n[SUCCESS] Camila hair corrected.")
print("[OK] Skeletal animation preserved.")
print("[OK] Hair morph animation preserved.")
print("[OK] Backup:", backup)
