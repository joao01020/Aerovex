extends RefCounted

const Currency = preload(
    "res://scripts/finance/currency.gd"
)

const FEE_BPS: int = 100
const BASIS_POINTS: int = 10000


@warning_ignore("integer_division")
func create_quote(
    satoshis: int,
    price_cents: int
) -> Dictionary:
    if satoshis <= 0 or price_cents <= 0:
        return {}

    var gross := Currency.btc_to_brl(
        satoshis,
        price_cents
    )

    if gross <= 0:
        return {}

    # Round the fee upwards to the nearest cent.
    var fee: int = gross / BASIS_POINTS * FEE_BPS

    var remainder: int = gross % BASIS_POINTS

    fee += (
        remainder * FEE_BPS + BASIS_POINTS - 1
    ) / BASIS_POINTS

    var net: int = gross - fee

    if net <= 0:
        return {}

    return {
        "satoshis": satoshis,
        "price_cents": price_cents,
        "gross_cents": gross,
        "fee_cents": fee,
        "net_cents": net,
        "fee_bps": FEE_BPS
    }
