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
	sign_mat = StandardMaterial3D.new()
	sign_mat.albedo_color = c
	sign_mat.emission_enabled = true
	sign_mat.emission = c
	sign_mat.emission_energy_multiplier = 0.2
	build_dispenser(self, c, sign_mat)
	var l := Geo.label(self, "%s\n%s\n%d" % [info["name"], info["desc"], info["cost"]], Vector3(0, 3.12, -0.75), 30, Color.WHITE)
	l.rotation.y = PI
	# The perk's name on the dispenser's touch screen, wrapped to fit it.
	var scr := Geo.label(self, info["name"], Vector3(0, 1.48, -0.675), 40, Color.WHITE)
	scr.rotation.y = PI
	scr.pixel_size = 0.002
	scr.outline_size = 10
	scr.outline_modulate = c.darkened(0.6)
	scr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scr.width = 0.44 / scr.pixel_size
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
	if Game.spend(info["cost"], player):
		player.add_perk(perk_id)
		Game.message.emit(info["name"])
		Game.audio.play_on(vend_voice, "perk_vend")
		Game.audio.play_on(voice, "perk_jingle_" + perk_id)
		jingle_timer = _next_jingle_wait()
		var drink_delay := float(Game.audio.perk_jingle_config().get("drink_delay", 0.5))
		get_tree().create_timer(drink_delay).timeout.connect(Game.audio.play.bind("perk_drink"))


## A soda-fountain dispenser, as at the lobby's drinks station: a tall rounded body in color with a
## lit touch screen (screen), a push button, a white dispensing nook with nozzle and drip tray, and a
## steel ice bin on top. Built on n with its back at n's origin and its front towards -Z; the body
## is solid (layer 1).
static func build_dispenser(n: Node3D, color: Color, screen: Material) -> void:
	var white := Color(0.94, 0.94, 0.95)
	var steel := Color(0.72, 0.73, 0.76)
	Geo.box(n, Vector3(0, 0.95, -0.33), Vector3(0.72, 1.9, 0.62), color)
	# Rounded top: a flattened cylinder across the body.
	var top := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.36
	cm.bottom_radius = 0.36
	cm.height = 0.62
	cm.radial_segments = 20
	top.mesh = cm
	top.material_override = Geo.mat(color)
	top.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3(1.0, 0.45, 1.0)), Vector3(0, 1.9, -0.33))
	n.add_child(top)
	Geo.deco(n, Vector3(0, 0.04, -0.34), Vector3(0.76, 0.08, 0.66), Color(0.1, 0.1, 0.11))
	# Touch screen in a white bezel, and the push button under it.
	Geo.deco(n, Vector3(0, 1.48, -0.645), Vector3(0.56, 0.42, 0.02), white)
	var scr := Geo.deco(n, Vector3(0, 1.48, -0.66), Vector3(0.48, 0.34, 0.02), color)
	scr.material_override = screen
	Geo.deco(n, Vector3(0, 1.2, -0.66), Vector3(0.1, 0.1, 0.03), Color(0.85, 0.1, 0.12), 1.0)
	# Dispensing nook: white surround, dark recess, nozzle, drip tray.
	Geo.deco(n, Vector3(0, 0.86, -0.645), Vector3(0.5, 0.5, 0.02), white)
	Geo.deco(n, Vector3(0, 0.86, -0.66), Vector3(0.36, 0.38, 0.02), Color(0.12, 0.12, 0.13))
	Geo.deco(n, Vector3(0, 0.99, -0.69), Vector3(0.1, 0.08, 0.08), steel)
	Geo.deco(n, Vector3(0, 0.66, -0.72), Vector3(0.42, 0.04, 0.16), steel)
	# Steel ice bin on top, with its dark grille and a stripe of the body's colour.
	Geo.deco(n, Vector3(0, 2.4, -0.27), Vector3(0.62, 0.72, 0.5), steel, 0.05)
	Geo.deco(n, Vector3(0.08, 2.44, -0.53), Vector3(0.3, 0.5, 0.02), Color(0.08, 0.08, 0.09))
	Geo.deco(n, Vector3(-0.22, 2.4, -0.53), Vector3(0.06, 0.6, 0.02), color, 0.4)
