extends SceneTree

const Codec = preload(
    "res://scripts/core/persistence/save_codec.gd"
)

var passed := 0
var failed := 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        print("[FAIL] ", description)


func roundtrip(value: Variant) -> Dictionary:
    var encoded := Codec.encode(value)

    if not encoded["ok"]:
        return encoded

    var parser := JSON.new()

    if parser.parse(
        JSON.stringify(encoded["value"], "", true, true)
    ) != OK:
        return Codec.failure("JSON parse failed")

    return Codec.decode(parser.data)


func check_roundtrip(
    value: Variant,
    description: String
) -> void:
    var decoded := roundtrip(value)

    check(
        decoded["ok"]
        and typeof(decoded["value"]) == typeof(value)
        and decoded["value"] == value,
        description
    )


func run_tests() -> void:
    check_roundtrip(100, "Integer preserved")
    check_roundtrip(-42, "Negative integer preserved")
    check_roundtrip(100.0, "Integral float preserved")
    check_roundtrip(75.125, "Fractional float preserved")
    check_roundtrip(0.12345678901234567, "Float precision preserved")

    check_roundtrip(
        9223372036854775807,
        "Maximum int64 preserved"
    )

    check_roundtrip(
        -9223372036854775807 - 1,
        "Minimum int64 preserved"
    )

    check_roundtrip(
        9007199254740993,
        "Integer beyond JSON safe range preserved"
    )

    check_roundtrip(true, "Boolean true preserved")
    check_roundtrip(false, "Boolean false preserved")
    check_roundtrip(null, "Null preserved")
    check_roundtrip("GENESIS", "String preserved")
    check_roundtrip("João Vitor", "Unicode preserved")

    check_roundtrip(
        [1, 1.0, false, null, "BTC"],
        "Mixed array preserved"
    )

    check_roundtrip(
        {
            "player": {"energy": 100.0},
            "world": {"night": 1},
            "finance": {"balance": 9223372036854775807}
        },
        "Nested dictionary preserved"
    )

    check_roundtrip(
        {"t": "int", "v": "123"},
        "User dictionary cannot collide with codec"
    )

    check_roundtrip({}, "Empty dictionary preserved")
    check_roundtrip([], "Empty array preserved")

    check(
        not Codec.encode(INF)["ok"],
        "Reject infinity"
    )

    check(
        not Codec.encode(NAN)["ok"],
        "Reject NaN"
    )

    check(
        not Codec.encode(Vector3.ZERO)["ok"],
        "Reject unsupported engine type"
    )

    check(
        not Codec.encode({1: "invalid"})["ok"],
        "Reject non-string dictionary key"
    )

    check(
        not Codec.decode_value(
            {"t": "unknown", "v": 1}
        )["ok"],
        "Reject unknown type"
    )

    check(
        not Codec.decode_value(
            {"t": "int", "v": "9223372036854775808"}
        )["ok"],
        "Reject positive integer overflow"
    )

    check(
        not Codec.decode_value(
            {"t": "int", "v": "-9223372036854775809"}
        )["ok"],
        "Reject negative integer overflow"
    )

    check(
        not Codec.decode_value(
            {"t": "int", "v": "1.5"}
        )["ok"],
        "Reject invalid integer"
    )

    check(
        not Codec.decode_value(
            {"t": "bool", "v": "true"}
        )["ok"],
        "Reject invalid boolean"
    )

    check(
        not Codec.decode_value(
            {"t": "float", "v": "NaN"}
        )["ok"],
        "Reject malformed float"
    )

    check(
        not Codec.decode_value(
            {"t": "null", "v": 1}
        )["ok"],
        "Reject malformed null"
    )

    check(
        not Codec.decode({
            "codec": "unknown",
            "payload": {}
        })["ok"],
        "Reject unsupported codec version"
    )

    var deep: Variant = 0

    for index in range(40):
        deep = [deep]

    check(
        not Codec.encode(deep)["ok"],
        "Reject excessive nesting"
    )

    print("===== SAVE CODEC TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)

    quit(0 if failed == 0 else 1)
