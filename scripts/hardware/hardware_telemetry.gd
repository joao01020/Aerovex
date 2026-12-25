extends RefCounted

const SurveillanceTelemetry = preload(
    "res://scripts/hardware/surveillance_telemetry.gd"
)

var surveillance_telemetry := SurveillanceTelemetry.new()


func collect(world: Node) -> String:
    var atmosphere = world.get_node_or_null("Atmosphere")
    var drone = world.get_node_or_null("Drone")
    var finance = world.get_node_or_null("FinanceService")

    if atmosphere == null or drone == null or finance == null:
        return ""

    var motors: Array = drone.get_motor_health()

    if motors.size() != 4:
        return ""

    var balance: String = finance.format_btc(
        finance.get_balance()
    )

    balance = balance.replace(" BTC", "").replace(".", ",")

    var price: String = finance.format_brl(
        finance.get_btc_price()
    )

    var change: String = (
        "%+.2f%%" % finance.get_market().get_change_percent()
    ).replace(".", ",")

    var balance_brl: String = finance.format_brl(
        finance.estimate_brl(finance.get_balance())
    )

    var security := surveillance_telemetry.collect(world)

    return "TEL;%s;%d;%d;%d;%d;%d;%s;%s;%s;%d;%d;%d;%s\n" % [
        atmosphere.get_world_time(),
        roundi(drone.get_integrity()),
        roundi(motors[0]),
        roundi(motors[1]),
        roundi(motors[2]),
        roundi(motors[3]),
        balance,
        price,
        change,
        int(security["status"]),
        int(security["exposure"]),
        int(security["compromised"]),
        balance_brl
    ]
