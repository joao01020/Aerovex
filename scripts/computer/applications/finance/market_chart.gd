extends Control

const GRID_COLOR := Color("#354453")
const LINE_COLOR := Color("#79d5a4")

var prices: Array[int] = []


func _ready() -> void:
    custom_minimum_size = Vector2(0, 160)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_prices(values: Array[int]) -> void:
    prices = values.duplicate()
    queue_redraw()


func _draw() -> void:
    if size.x <= 20.0 or size.y <= 20.0:
        return

    var area := Rect2(
        Vector2(10, 10),
        size - Vector2(20, 20)
    )

    for index in range(5):
        var y := area.position.y + (
            area.size.y * float(index) / 4.0
        )

        draw_line(
            Vector2(area.position.x, y),
            Vector2(area.end.x, y),
            GRID_COLOR,
            1.0
        )

    if prices.is_empty():
        return

    if prices.size() == 1:
        draw_line(
            Vector2(area.position.x, area.get_center().y),
            Vector2(area.end.x, area.get_center().y),
            LINE_COLOR,
            2.0,
            true
        )
        return

    var lowest: int = int(prices.min())
    var highest: int = int(prices.max())

    var spread := maxf(
        float(highest - lowest),
        100.0
    )

    var points := PackedVector2Array()

    for index in range(prices.size()):
        var x := area.position.x + (
            float(index) / float(prices.size() - 1)
        ) * area.size.x

        var normalized := (
            float(prices[index] - lowest) / spread
        )

        var y := area.end.y - normalized * area.size.y

        points.append(Vector2(x, y))

    draw_polyline(
        points,
        LINE_COLOR,
        2.0,
        true
    )
