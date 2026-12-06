extends Node3D
## Chalk weapon outline on a wall. Buy the gun, or buy ammo if you already own it.
## Local -Z faces into the room.

const Geo := preload("res://scripts/geo.gd")
const W := preload("res://scripts/weapons.gd")
const InteractArea := preload("res://scripts/interact_area.gd")

var weapon_id := "m14"
var cost := 500


func _ready() -> void:
	var chalk := Color(0.92, 0.92, 0.85)
	# Simple chalk silhouette of a gun.
	Geo.deco(self, Vector3(0, 1.45, -0.02), Vector3(0.9, 0.08, 0.01), chalk, 0.6)
	Geo.deco(self, Vector3(0.28, 1.33, -0.02), Vector3(0.08, 0.22, 0.01), chalk, 0.6)
	Geo.deco(self, Vector3(-0.38, 1.38, -0.02), Vector3(0.22, 0.14, 0.01), chalk, 0.6)
	var l := Geo.label(self, "%s\n%d" % [W.DATA[weapon_id]["name"], cost], Vector3(0, 1.8, -0.03), 36, chalk)
	l.rotation.y = PI
	Geo.light(self, Vector3(0, 2.4, -0.9), Color(1, 0.9, 0.75), 0.7, 3.5)
	InteractArea.create(self, Vector3(2.0, 2.5, 2.4), Vector3(0, 1.2, -1.1))


func _ammo_cost(player: Node) -> int:
	return 4500 if player.is_upgraded(weapon_id) else int(cost / 2.0)


func get_prompt(player: Node) -> String:
	var n: String = W.DATA[weapon_id]["name"]
	if player.has_weapon(weapon_id):
		return "Press E to buy %s ammo [Cost: %d]" % [n, _ammo_cost(player)]
	return "Press E to buy %s [Cost: %d]" % [n, cost]


func interact(player: Node) -> void:
	if player.has_weapon(weapon_id):
		if player.ammo_full(weapon_id):
			Game.message.emit("Ammo is full")
			return
		if Game.spend(_ammo_cost(player), player):
			player.refill_ammo(weapon_id)
	elif Game.spend(cost, player):
		player.give_weapon(weapon_id)
