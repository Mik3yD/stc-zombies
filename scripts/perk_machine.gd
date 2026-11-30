extends Node3D
## Perk vending machine. Local -Z faces into the room.

const Geo := preload("res://scripts/geo.gd")
const InteractArea := preload("res://scripts/interact_area.gd")

const PERKS := {
	"tough_nut": {"name": "Tough Nut Cola", "desc": "More health", "cost": 2500, "power": true, "color": Color(0.85, 0.15, 0.1)},
	"fast_hands": {"name": "Fast Hands Fizz", "desc": "Faster reloads", "cost": 3000, "power": true, "color": Color(0.1, 0.7, 0.2)},
	"rapid_fire": {"name": "Rapid Fire Root Beer", "desc": "Faster fire rate", "cost": 2000, "power": true, "color": Color(0.9, 0.55, 0.1)},
	"second_chance": {"name": "Second Chance Soda", "desc": "Revive yourself (3 uses)", "cost": 500, "power": false, "color": Color(0.2, 0.45, 0.95)},
}

var perk_id := "tough_nut"
var light: OmniLight3D
var sign_mat: StandardMaterial3D
## Plays from the machine: the vend clunk when bought, and its jingle when bought and now and
## then on its own once it has power (data/audio.json "perk_jingle").
var voice: AudioStreamPlayer3D
var vend_voice: AudioStreamPlayer3D
var jingle_timer := 0.0


func _ready() -> void:
	var info: Dictionary = PERKS[perk_id]
	var c: Color = info["color"]
	Geo.box(self, Vector3(0, 1.1, -0.45), Vector3(1.1, 2.2, 0.9), c.darkened(0.55))
	sign_mat = StandardMaterial3D.new()
	sign_mat.albedo_color = c
	sign_mat.emission_enabled = true
	sign_mat.emission = c
	sign_mat.emission_energy_multiplier = 0.2
	var front := Geo.deco(self, Vector3(0, 1.4, -0.91), Vector3(0.9, 1.1, 0.02), c)
	front.material_override = sign_mat
	var l := Geo.label(self, "%s\n%s\n%d" % [info["name"], info["desc"], info["cost"]], Vector3(0, 2.45, -0.92), 30, Color.WHITE)
	l.rotation.y = PI
	light = Geo.light(self, Vector3(0, 1.8, -1.6), c, 1.5, 4.0)
	light.visible = not info["power"]
	if not info["power"]:
		sign_mat.emission_energy_multiplier = 2.0
	Game.power_turned_on.connect(_on_power)
	voice = AudioStreamPlayer3D.new()
	voice.position = Vector3(0, 1.6, -0.9)
	add_child(voice)
	vend_voice = AudioStreamPlayer3D.new()
	vend_voice.position = Vector3(0, 0.6, -0.9)
	add_child(vend_voice)
	jingle_timer = _next_jingle_wait()
	InteractArea.create(self, Vector3(2.0, 2.5, 2.4), Vector3(0, 1.2, -1.5))


func _process(delta: float) -> void:
	if PERKS[perk_id]["power"] and not Game.power_on:
		return
	jingle_timer -= delta
	if jingle_timer > 0.0:
		return
	jingle_timer = _next_jingle_wait()
	if voice.playing or randf() >= float(Game.audio.perk_jingle_config().get("chance", 0.15)):
		return
	Game.audio.play_on(voice, "perk_jingle_" + perk_id)


func _next_jingle_wait() -> float:
	var cfg: Dictionary = Game.audio.perk_jingle_config()
	return randf_range(float(cfg.get("interval_min", 30.0)), float(cfg.get("interval_max", 60.0)))


func _on_power() -> void:
	light.visible = true
	sign_mat.emission_energy_multiplier = 2.0


func get_prompt(player: Node) -> String:
	var info: Dictionary = PERKS[perk_id]
	if info["power"] and not Game.power_on:
		return "The power must be turned on"
	if player.has_perk(perk_id):
		return ""
	if perk_id == "second_chance" and player.self_revives <= 0:
		return "Out of order"
	return "Press E to buy %s [Cost: %d]" % [info["name"], info["cost"]]


func interact(player: Node) -> void:
	var info: Dictionary = PERKS[perk_id]
	if info["power"] and not Game.power_on:
		return
	if player.has_perk(perk_id) or (perk_id == "second_chance" and player.self_revives <= 0):
		return
	if Game.spend(info["cost"]):
		player.add_perk(perk_id)
		Game.message.emit(info["name"])
		Game.audio.play_on(vend_voice, "perk_vend")
		Game.audio.play_on(voice, "perk_jingle_" + perk_id)
		jingle_timer = _next_jingle_wait()
		var drink_delay := float(Game.audio.perk_jingle_config().get("drink_delay", 0.5))
		get_tree().create_timer(drink_delay).timeout.connect(Game.audio.play.bind("perk_drink"))
