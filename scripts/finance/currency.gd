extends RefCounted

const SATOSHIS_PER_BTC: int = 100000000
const CENTS_PER_BRL: int = 100

const INITIAL_BTC_PRICE: int = 27238661
const MAX_INT: int = 9223372036854775807


@warning_ignore("integer_division")
static func format_btc(satoshis: int) -> String:
    if satoshis < 0:
        return "Invalid BTC"

    var whole: int = satoshis / SATOSHIS_PER_BTC
    var fraction: int = satoshis % SATOSHIS_PER_BTC

    return "%d.%08d BTC" % [whole, fraction]


@warning_ignore("integer_division")
static func format_brl(cents: int) -> String:
    if cents < 0:
        return "Invalid BRL"

    var whole: int = cents / CENTS_PER_BRL
    var fraction: int = cents % CENTS_PER_BRL

    var digits := str(whole)
    var formatted := ""

    for index in range(digits.length()):
        if index > 0 and (digits.length() - index) % 3 == 0:
            formatted += "."

        formatted += digits[index]

    return "R$ %s,%02d" % [formatted, fraction]


@warning_ignore("integer_division")
static func btc_to_brl(
    satoshis: int,
    price_cents: int
) -> int:
    if satoshis < 0 or price_cents <= 0:
        return -1

    if satoshis > MAX_INT / price_cents:
        return -1

    return (satoshis * price_cents) / SATOSHIS_PER_BTC


static func format_estimate(
    satoshis: int,
    price_cents: int
) -> String:
    var cents := btc_to_brl(satoshis, price_cents)

    if cents < 0:
        return "Unavailable"

    return "≈ " + format_brl(cents)
