extends Node3D
## Pack-a-Punch: upgrades the weapon in your hands. Needs power. Local -Z faces into the room.

const Geo := preload("res://scripts/geo.gd")
const W := preload("res://scripts/weapons.gd")
const InteractArea := preload("res://scripts/interact_area.gd")
const COST := 5000

var light: OmniLight3D
var busy := false


func _ready() -> void:
	Geo.box(self, Vector3(0, 0.75, -0.6), Vector3(1.6, 1.5, 1.2), Color(0.2, 0.12, 0.3))
	Geo.deco(self, Vector3(0, 1.55, -0.6), Vector3(1.0, 0.1, 0.8), Color(0.6, 0.2, 1.0), 1.0)
	var l := Geo.label(self, "PACK-A-PUNCH\n%d" % COST, Vector3(0, 2.1, -1.21), 36, Color(0.85, 0.6, 1.0))
	l.rotation.y = PI
	light = Geo.light(self, Vector3(0, 2.0, -1.8), Color(0.6, 0.2, 1.0), 2.0, 5.0)
	light.visible = false
	Game.power_turned_on.connect(func(): light.visible = true)
	InteractArea.create(self, Vector3(2.4, 2.5, 2.4), Vector3(0, 1.2, -1.9))


func get_prompt(player: Node) -> String:
	if not Game.power_on:
		return "The power must be turned on"
	if busy:
		return ""
	var id: String = player.current_weapon_id()
	if id == "":
		return ""
	if player.is_upgraded(id):
		return "This weapon is already upgraded"
	return "Press E to Pack-a-Punch %s [Cost: %d]" % [W.DATA[id]["name"], COST]


func interact(player: Node) -> void:
	if not Game.power_on or busy:
		return
	var id: String = player.current_weapon_id()
	if id == "" or player.is_upgraded(id):
		return
	if Game.spend(COST, player):
		busy = true
		player.upgrade_current()
		Game.message.emit(W.display_name(id, true).to_upper())
		await get_tree().create_timer(1.0).timeout
		busy = false
