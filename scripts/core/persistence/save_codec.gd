extends RefCounted

const Validator = preload(
    "res://scripts/core/persistence/save_validator.gd"
)

const CODEC_VERSION := "typed-json-v1"


static func success(value: Variant) -> Dictionary:
    return {
        "ok": true,
        "value": value
    }


static func failure(reason: String) -> Dictionary:
    return {
        "ok": false,
        "error": reason
    }


static func encode(value: Variant) -> Dictionary:
    if not Validator.is_supported(value):
        return failure("Unsupported value")

    return success({
        "codec": CODEC_VERSION,
        "payload": encode_value(value)
    })


static func encode_value(value: Variant) -> Dictionary:
    match typeof(value):
        TYPE_NIL:
            return {"t": "null"}

        TYPE_BOOL:
            return {"t": "bool", "v": value}

        TYPE_INT:
            return {"t": "int", "v": str(value)}

        TYPE_FLOAT:
            return {
                "t": "float",
                "v": JSON.stringify(value, "", true, true)
            }

        TYPE_STRING:
            return {"t": "string", "v": value}

        TYPE_ARRAY:
            var items: Array = []

            for item in value:
                items.append(encode_value(item))

            return {"t": "array", "v": items}

        TYPE_DICTIONARY:
            var entries: Dictionary = {}

            for key in value:
                entries[key] = encode_value(value[key])

            return {"t": "dictionary", "v": entries}

    return {}


static func decode(encoded: Variant) -> Dictionary:
    if not encoded is Dictionary:
        return failure("Invalid envelope")

    if encoded.size() != 2:
        return failure("Invalid envelope fields")

    if encoded.get("codec") != CODEC_VERSION:
        return failure("Unsupported codec")

    if not encoded.has("payload"):
        return failure("Missing payload")

    return decode_value(encoded["payload"])


static func decode_value(
    node: Variant,
    depth: int = 0
) -> Dictionary:
    if depth > Validator.MAX_DEPTH:
        return failure("Maximum depth exceeded")

    if not node is Dictionary:
        return failure("Invalid typed node")

    var kind: Variant = node.get("t")

    if not kind is String:
        return failure("Missing type")

    if kind == "null":
        if node.size() != 1:
            return failure("Invalid null")

        return success(null)

    if node.size() != 2 or not node.has("v"):
        return failure("Invalid typed fields")

    var value: Variant = node["v"]

    match kind:
        "bool":
            if value is bool:
                return success(value)

        "string":
            if value is String:
                return success(value)

        "int":
            if not value is String:
                return failure("Invalid integer type")

            if value.length() > 20:
                return failure("Integer overflow")

            if not value.is_valid_int():
                return failure("Invalid integer")

            var number := int(value)

            # Reject overflow and noncanonical representations.
            if str(number) != value:
                return failure("Integer out of range")

            return success(number)

        "float":
            if not value is String:
                return failure("Invalid float type")

            if value.length() > 128:
                return failure("Invalid float length")

            var parser := JSON.new()

            if parser.parse(value) != OK:
                return failure("Invalid float")

            if not (parser.data is float or parser.data is int):
                return failure("Invalid numeric value")

            var number := float(parser.data)

            if not is_finite(number):
                return failure("Non-finite float")

            return success(number)

        "array":
            if not value is Array:
                return failure("Invalid array")

            var items: Array = []

            for item in value:
                var decoded := decode_value(
                    item, depth + 1
                )

                if not decoded["ok"]:
                    return decoded

                items.append(decoded["value"])

            return success(items)

        "dictionary":
            if not value is Dictionary:
                return failure("Invalid dictionary")

            var entries: Dictionary = {}

            for key in value:
                if not key is String:
                    return failure("Invalid dictionary key")

                var decoded := decode_value(
                    value[key], depth + 1
                )

                if not decoded["ok"]:
                    return decoded

                entries[key] = decoded["value"]

            return success(entries)

    return failure("Invalid or unknown type")
