extends RefCounted

enum Style {
	CONTEMPORARY,
	TRADITIONAL,
	SHED_ROOF,
	TWO_STORY,
	SIMPLE,
	L_SHAPED
}

const STYLE_NAMES := [
	"Contemporary",
	"Traditional",
	"Shed roof",
	"Two story",
	"Simple",
	"L-shaped"
]

const STYLE_WEIGHTS := [5, 5, 4, 3, 3, 3]

var assignments: Dictionary = {}
var seed_value: int


func _init(world_seed: int) -> void:
	seed_value = world_seed


func assign_houses(candidates: Array[Vector3]) -> void:
	assignments.clear()

	var positions: Array[Vector3] = []

	for position_value in candidates:
		if not positions.has(position_value):
			positions.append(position_value)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 91837

	var styles: Array[int] = []

	for i in range(positions.size()):
		var slot := i % 23
		var boundary := 0

		for style in range(STYLE_WEIGHTS.size()):
			boundary += STYLE_WEIGHTS[style]

			if slot < boundary:
				styles.append(style)
				break

	for i in range(styles.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var temporary := styles[i]
		styles[i] = styles[j]
		styles[j] = temporary

	for i in range(positions.size()):
		assignments[positions[i]] = styles[i]


func get_style(origin: Vector3) -> int:
	return int(assignments.get(origin, Style.SIMPLE))


func get_summary() -> Dictionary:
	var summary: Dictionary = {}

	for style_name in STYLE_NAMES:
		summary[style_name] = 0

	for style in assignments.values():
		var style_name: String = STYLE_NAMES[int(style)]
		summary[style_name] += 1

	return summary


func print_summary() -> void:
	print("[ResidentialLayout] Houses: ", assignments.size())

	var summary := get_summary()

	for style_name in STYLE_NAMES:
		print(
			"[ResidentialLayout] ",
			style_name,
			": ",
			summary[style_name]
		)
