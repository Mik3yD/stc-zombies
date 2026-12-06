extends Node3D
## Mall power switch. Turns on perks and Pack-a-Punch. Local -Z faces into the room.

const Geo := preload("res://scripts/geo.gd")
const InteractArea := preload("res://scripts/interact_area.gd")

var lever: MeshInstance3D
var lamp: OmniLight3D


func _ready() -> void:
	Geo.box(self, Vector3(0, 1.3, -0.2), Vector3(1.0, 1.4, 0.4), Color(0.3, 0.32, 0.3))
	lever = Geo.deco(self, Vector3(0, 1.1, -0.45), Vector3(0.1, 0.5, 0.1), Color(0.8, 0.1, 0.1))
	var l := Geo.label(self, "POWER", Vector3(0, 2.2, -0.41), 40, Color(1, 0.85, 0.2))
	l.rotation.y = PI
	lamp = Geo.light(self, Vector3(0, 2.4, -1.0), Color(1, 0.2, 0.1), 1.0, 4.0)
	InteractArea.create(self, Vector3(2.0, 2.5, 2.4), Vector3(0, 1.2, -1.3))


func get_prompt(_player: Node) -> String:
	return "" if Game.power_on else "Press E to turn on the power"


func interact(_player: Node) -> void:
	if Game.power_on:
		return
	_show_on()
	Game.turn_power_on()


func _show_on() -> void:
	create_tween().tween_property(lever, "position:y", 1.5, 0.3)
	lamp.light_color = Color(0.3, 1.0, 0.3)


## For joiners (Net): the lever's up once the power is on.
func net_state() -> bool:
	return Game.power_on


func net_apply(on: bool) -> void:
	if on and lamp.light_color != Color(0.3, 1.0, 0.3):
		_show_on()
