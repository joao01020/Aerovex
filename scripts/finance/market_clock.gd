extends RefCounted

const MarketService = preload(
    "res://scripts/finance/market_service.gd"
)

const UPDATE_INTERVAL: float = 600.0

var _market: MarketService
var _accumulated_seconds: float = 0.0
var _total_updates: int = 0
var _save_advance_busy := false


func _init(market: MarketService) -> void:
    _market = market


func advance_time(seconds: float) -> int:
    if _market == null or _save_advance_busy:
        return 0

    if not is_finite(seconds) or seconds <= 0.0:
        return 0

    _save_advance_busy = true
    _accumulated_seconds += seconds

    var updates: int = int(
        floor(_accumulated_seconds / UPDATE_INTERVAL)
    )

    if updates == 0:
        _save_advance_busy = false
        return 0

    _accumulated_seconds -= (
        updates * UPDATE_INTERVAL
    )

    for index in range(updates):
        _market.advance_market()

    _total_updates += updates
    _save_advance_busy = false

    return updates


func get_remaining_seconds() -> float:
    return UPDATE_INTERVAL - _accumulated_seconds


func get_total_updates() -> int:
    return _total_updates
