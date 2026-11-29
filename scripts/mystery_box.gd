extends Node3D
## Mystery Box: pay 950 for a random weapon. Sometimes the teddy bear shows up and the box moves.
## locations is an Array of [position: Vector3, facing: Vector3]; facing points into the room.

const Geo := preload("res://scripts/geo.gd")
const W := preload("res://scripts/weapons.gd")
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
var timer := 0.0
var cycle_timer := 0.0
var lid: MeshInstance3D
var name_label: Label3D
var beam: MeshInstance3D
var glow: OmniLight3D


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
				name_label.text = W.DATA[W.BOX_POOL[randi() % W.BOX_POOL.size()]]["name"]
			if timer <= 0.0:
				_finish_roll()
		State.OFFERING:
			timer -= delta
			if timer <= 0.0:
				_close()


func _finish_roll() -> void:
	uses += 1
	if uses > 3 and locations.size() > 1 and randf() < 0.15:
		state = State.MOVING
		name_label.text = "TEDDY BEAR — bye bye!"
		Game.refund(COST)
		Game.message.emit("The box is moving...")
		await get_tree().create_timer(2.5).timeout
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
		if not Game.player.has_weapon(id):
			pool.append(id)
	if pool.is_empty():
		pool = W.BOX_POOL.duplicate()
	offered_id = pool[randi() % pool.size()]
	name_label.text = W.DATA[offered_id]["name"]
	state = State.OFFERING
	timer = OFFER_TIME


func _close() -> void:
	state = State.IDLE
	offered_id = ""
	name_label.text = ""
	create_tween().tween_property(lid, "position:y", 0.84, 0.2)


func get_prompt(_player: Node) -> String:
	match state:
		State.IDLE:
			return "Press E for a random weapon [Cost: %d]" % COST
		State.OFFERING:
			return "Press E to take %s" % W.DATA[offered_id]["name"]
	return ""


func interact(player: Node) -> void:
	match state:
		State.IDLE:
			if Game.spend(COST):
				state = State.ROLLING
				timer = ROLL_TIME
				cycle_timer = 0.0
				create_tween().tween_property(lid, "position:y", 1.3, 0.3)
		State.OFFERING:
			player.give_weapon(offered_id)
			_close()
