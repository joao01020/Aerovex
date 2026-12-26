extends RefCounted


static func is_active(
    hour: float,
    start_hour: float,
    end_hour: float
) -> bool:
    if start_hour < end_hour:
        return hour >= start_hour and hour < end_hour

    return hour >= start_hour or hour < end_hour
