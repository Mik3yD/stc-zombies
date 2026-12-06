extends Node3D
## Mystery Box: pay 950 for a random weapon. Sometimes the teddy bear shows up and the box moves.
## locations is an Array of [position: Vector3, facing: Vector3]; facing points into the room.

const Geo := preload("res://scripts/geo.gd")
const W := preload("res://scripts/weapons.gd")
const RayGunModel := preload("res://scripts/ray_gun_model.gd")
const InteractArea := preload("res://scripts/interact_area.gd")
const COST := 950
const ROLL_TIME := 3.5
const OFFER_TIME := 9.0

enum State { IDLE, ROLLING, OFFERING, MOVING }

var locations: Array = []
var current := 0
var state: State = State.IDLE
var uses := 0
var offered_id := ""
## Who paid for the spin in progress: only they can take the gun it offers.
var buyer: Node3D = null
var timer := 0.0
var cycle_timer := 0.0
var lid: MeshInstance3D
var name_label: Label3D
var beam: MeshInstance3D
var glow: OmniLight3D
## Plays the box's sounds from the box: the jingle while it spins (stopped when the lid shuts),
## the lid closing and the teddy bear's giggle. Its "bye bye" plays everywhere, as in NZ:P.
var voice: AudioStreamPlayer3D
## The gun floating between the box and the open lid: cycles while rolling, then shows the offer.
var gun_display: Node3D
var gun_shown := ""
## data/weapon_models.json "models", and the loaded box gun scenes.
static var _models: Dictionary = {}
static var _scenes := {}


func _ready() -> void:
	# Player-only collision (layer 7) so the box can move without rebaking navigation.
	Geo.box(self, Vector3(0, 0.4, 0), Vector3(1.5, 0.8, 0.7), Color(0.35, 0.22, 0.12), 64)
	lid = Geo.deco(self, Vector3(0, 0.84, 0), Vector3(1.55, 0.08, 0.75), Color(0.3, 0.18, 0.1))
	var mark := Geo.label(self, "?", Vector3(0, 0.45, -0.36), 45, Color(0.4, 0.8, 1.0))
	mark.rotation.y = PI
	# 1.75 m: the open lid sits at 1.3 m and the text is about 0.45 m tall, so it clears the lid.
	name_label = Geo.label(self, "", Vector3(0, 1.75, 0), 56, Color(1, 1, 0.7), true)
	# The weapon name sits inside the beam: draw it after the beam so it's always readable.
	name_label.render_priority = 10
	# Faint and see-through: up close a solid, bright beam became a white block over the weapon name.
	# The see-through comes from the material's alpha: GeometryInstance3D.transparency has no effect
	# in the Compatibility renderer this game falls back to on older graphics cards.
	beam = Geo.deco(self, Vector3(0, 6.0, 0), Vector3(0.5, 12.0, 0.5), Color(0.4, 0.8, 1.0))
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.albedo_color = Color(0.4, 0.8, 1.0, 0.18)
	beam.material_override = beam_mat
	glow = Geo.light(self, Vector3(0, 1.4, -0.8), Color(0.4, 0.8, 1.0), 1.2, 4.0)
	InteractArea.create(self, Vector3(2.6, 2.5, 3.0), Vector3(0, 1.2, -0.8))
	voice = AudioStreamPlayer3D.new()
	voice.position = Vector3(0, 0.9, 0)
	add_child(voice)
	gun_display = Node3D.new()
	# Just in front of the beam (which is 0.5 m deep) so the beam doesn't haze over it.
	gun_display.position = Vector3(0, 0.6, -0.32)
	gun_display.visible = false
	add_child(gun_display)
	if _models.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_models.json"))
		if parsed is Dictionary:
			_models = parsed.get("models", {})
	_place()


func _place() -> void:
	var loc: Array = locations[current]
	transform = Transform3D(Basis.looking_at(loc[1], Vector3.UP), loc[0])


func _process(delta: float) -> void:
	match state:
		State.ROLLING:
			timer -= delta
			cycle_timer -= delta
			if cycle_timer <= 0.0:
				cycle_timer = 0.12
				var id: String = W.BOX_POOL[randi() % W.BOX_POOL.size()]
				name_label.text = W.DATA[id]["name"]
				_show_gun(id)
			if timer <= 0.0 and Game.is_authority():  # a joiner's box waits for the host's result
				_finish_roll()
		State.OFFERING:
			timer -= delta
			if timer <= 0.0 and Game.is_authority():
				_close()


func _finish_roll() -> void:
	uses += 1
	if uses > 3 and locations.size() > 1 and randf() < 0.15:
		state = State.MOVING
		name_label.text = "TEDDY BEAR — bye bye!"
		gun_display.visible = false
		Game.refund(COST, buyer)
		Game.audio.play("purchase")
		Game.audio.play_on(voice, "box_teddy_giggle")
		Game.message.emit("The box is moving...")
		await get_tree().create_timer(2.5).timeout
		Game.audio.play("box_bye_bye")
		var choices: Array = []
		for i in locations.size():
			if i != current:
				choices.append(i)
		current = choices[randi() % choices.size()]
		uses = 0
		_place()
		_close()
		return
	var pool: Array = []
	for id in W.BOX_POOL:
		if not (buyer if is_instance_valid(buyer) else Game.player).has_weapon(id):
			pool.append(id)
	if pool.is_empty():
		pool = W.BOX_POOL.duplicate()
	offered_id = pool[randi() % pool.size()]
	name_label.text = W.DATA[offered_id]["name"]
	_show_gun(offered_id)
	state = State.OFFERING
	timer = OFFER_TIME


func _close() -> void:
	state = State.IDLE
	Game.audio.play_on(voice, "box_close")
	offered_id = ""
	name_label.text = ""
	gun_display.visible = false
	create_tween().tween_property(lid, "position:y", 0.84, 0.2)


## Shows this weapon's gun (data/weapon_models.json "box_scene") lying on its side above the box,
## or a block in the weapon's colour if it has none.
func _show_gun(id: String) -> void:
	gun_display.visible = true
	if id == gun_shown:
		return
	gun_shown = id
	for c in gun_display.get_children():
		c.queue_free()
	var entry: Dictionary = _models.get(id, {})
	var length := float(entry.get("box_length", 0.6))
	var path := String(entry.get("box_scene", ""))
	if path != "" and not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	var scene: PackedScene = _scenes.get(path)
	if entry.get("builder", "") == "ray_gun":
		var built := RayGunModel.build_box()
		built.scale = Vector3.ONE * length
		gun_display.add_child(built)
	elif scene:
		var gun := scene.instantiate() as Node3D
		gun.scale = Vector3.ONE * length
		gun_display.add_child(gun)
		for mi in gun.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for s in m.mesh.get_surface_count():
				var mat := m.mesh.surface_get_material(s) as BaseMaterial3D
				if mat:
					# Self-lit so it reads clearly in the box's blue light (these models are only used here).
					mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
					mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		Geo.deco(gun_display, Vector3.ZERO, Vector3(length, 0.12, 0.08), W.DATA[id]["color"])


## The lid opens with the jingle and the guns start cycling.
func _start_roll() -> void:
	state = State.ROLLING
	timer = ROLL_TIME
	cycle_timer = 0.0
	Game.audio.play_on(voice, "box_open")
	create_tween().tween_property(lid, "position:y", 1.3, 0.3)
	# The gun rises out of the box while it rolls, ending just under the open lid.
	gun_display.position.y = 0.6
	create_tween().tween_property(gun_display, "position:y", 1.05, ROLL_TIME * 0.8)


## For joiners (Net): what the box is doing, where it is, the gun it offers and who paid.
func net_state() -> Array:
	return [int(state), current, offered_id, buyer.slot if is_instance_valid(buyer) else -1]


## A joiner's box follows the host's.
func net_apply(st: Array) -> void:
	var s: int = st[0]
	buyer = Game.net.player_by_slot(int(st[3])) if int(st[3]) >= 0 else null
	if int(st[1]) != current:
		current = int(st[1])
		_place()
		Game.audio.play("box_bye_bye")
	if s == int(state) and String(st[2]) == offered_id:
		return
	match s:
		State.IDLE:
			if state != State.IDLE:
				_close()
		State.ROLLING:
			_start_roll()
		State.OFFERING:
			state = State.OFFERING
			timer = OFFER_TIME
			offered_id = st[2]
			name_label.text = W.DATA[offered_id]["name"]
			_show_gun(offered_id)
		State.MOVING:
			state = State.MOVING
			name_label.text = "TEDDY BEAR — bye bye!"
			gun_display.visible = false
			Game.audio.play_on(voice, "box_teddy_giggle")


func get_prompt(player: Node) -> String:
	match state:
		State.IDLE:
			return "Press E for a random weapon [Cost: %d]" % COST
		State.OFFERING:
			if player != buyer:
				return ""
			return "Press E to take %s" % W.DATA[offered_id]["name"]
	return ""


func interact(player: Node) -> void:
	match state:
		State.IDLE:
			if Game.spend(COST, player):
				buyer = player
				_start_roll()
		State.OFFERING:
			if player != buyer:
				return  # the gun is for whoever paid for the spin
			player.give_weapon(offered_id)
			_close()
