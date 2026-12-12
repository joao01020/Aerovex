extends Node3D

const Entrance = preload(
    "res://scripts/environment/subway/subway_entrance.gd"
)

const TicketHall = preload(
    "res://scripts/environment/subway/ticket_hall.gd"
)

const Platform = preload(
    "res://scripts/environment/subway/subway_platform.gd"
)


func _ready() -> void:
    var entrance := Entrance.new()
    entrance.name = "Entrance"
    add_child(entrance)

    var hall := TicketHall.new()
    hall.name = "TicketHall"
    add_child(hall)

    var platform := Platform.new()
    platform.name = "Platform"
    add_child(platform)

    print("[Subway] Central station initialized.")
