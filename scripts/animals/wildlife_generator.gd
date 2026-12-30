extends Node3D

const DOG_SCENE := preload("res://scenes/animals/dog.tscn")

const GERMAN_SHEPHERD_MODEL := preload(
    "res://assets/models/animals/german_shepherd/german-shepherd.glb"
)

const GOLDEN_POSITION := Vector3(37.0, 0.5, -6.5)
const SHEPHERD_POSITION := Vector3(65.0, 0.5, 15.0)


func _ready() -> void:
    spawn_dog("GoldenRetriever", GOLDEN_POSITION)
    spawn_dog(
        "GermanShepherd",
        SHEPHERD_POSITION,
        GERMAN_SHEPHERD_MODEL
    )


func spawn_dog(
    dog_name: String,
    location: Vector3,
    breed_model: PackedScene = null
) -> void:
    var dog := DOG_SCENE.instantiate() as CharacterBody3D

    dog.name = dog_name
    dog.position = location

    if breed_model != null:
        dog.set("dog_model", breed_model)

    add_child(dog)

    if dog_name == "GermanShepherd":
        var barking = preload(
            "res://scripts/animals/dog_bark_audio.gd"
        ).new()

        barking.name = "BarkAudio"
        barking.position = Vector3(0, 0.45, 0)

        dog.add_child(barking)


    print("[Wildlife] ", dog_name, " spawned at ", location)
