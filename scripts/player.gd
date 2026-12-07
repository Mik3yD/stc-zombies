extends CharacterBody3D
## A player: movement, guns, melee, perks, health, points, getting downed and revived.
## The one on this device (is_local) has the camera, HUD and keyboard and mouse; others in the
## game (teammates) are seen as a coloured figure and driven by their own controls (ctl).

const W := preload("res://scripts/weapons.gd")
const RayGunModel := preload("res://scripts/ray_gun_model.gd")
const Controls := preload("res://scripts/player_controls.gd")
const InteractArea := preload("res://scripts/interact_area.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")

const WALK_SPEED := 4.6
const SPRINT_SPEED := 6.6
const AIM_SPEED := 2.8
const JUMP_VELOCITY := 4.5
const ACCEL := 12.0
const MOUSE_SENS := 0.0022
const MELEE_DAMAGE := 150
const MELEE_RANGE := 2.0
const BASE_FOV := 75.0
const AIM_FOV := 55.0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var head: Node3D
var camera: Camera3D
var viewmodel: Node3D
## Holds whichever gun is shown: the NZ:P model, or the box gun for weapons without one.
var gun_root: Node3D
var gun_mesh: MeshInstance3D
## The NZ:P arm-and-knife model shown while knifing (data/weapon_models.json "knife"), and
## its animation; the gun is hidden meanwhile. null if the model is missing.
var knife_model: Node3D = null
var knife_anim: AnimationPlayer = null
## The knife move playing: its [first, last] NZ:P frame, its length and how far in it is.
var knife_frames: Array = []
var knife_time := 0.0
var knife_elapsed := -1.0
var gun_mat: StandardMaterial3D
var gun_model: Node3D
var gun_model_scene := ""
## Viewmodel offset while aiming down sights for the current gun.
var aim_offset := Vector3(-0.22, 0.08, 0.12)
var muzzle_light: OmniLight3D
## Loaded from data/weapon_models.json.
var model_cfg: Dictionary = {}
## The current gun model's NZ:P animation (null for a static model or the box gun).
var gun_anim: AnimationPlayer = null
## This gun's reload in NZ:P frames (10 a second): [start, end], and the optional
## [start, end] of one shell going in, repeated once per shell loaded.
var reload_frames: Array = []
var reload_loop: Array = []
var reload_total := 0.0
var reload_shells := 1
var gun_anim_posed := false
## This gun's shot in NZ:P frames: [start, end]. fire_elapsed is -1 when no shot is playing.
var fire_frames: Array = []
var fire_elapsed := -1.0
var fire_duration := 0.0

var max_health := 100
var health := 100.0
var regen_delay := 0.0
var invulnerable := 0.0
var downed := false
var self_revives := 3
var perks := {}
## Debug cheat (F3 in Game): take no damage.
var god_mode := false

## Each weapon: {"id": String, "mag": int, "reserve": int, "upgraded": bool}
var weapons: Array = []
var current := 0
var fire_cooldown := 0.0
var reloading := 0.0
var melee_cooldown := 0.0
var aiming := false
var recoil := 0.0
var muzzle_timer := 0.0
var bob_time := 0.0

var interactables: Array = []
var focused: Node = null

## This device's player: camera, HUD, keyboard and mouse. Set before adding the player to the tree.
var is_local := true
## Join order, 0-3: the player's colour and name (P1-P4).
var slot := 0
## This player's own points (Game.add_points / spend / refund).
var points: int = Game.START_POINTS
## Where this player's buttons come from (local: this device, read each physics frame).
var ctl = Controls.new()
## Bled out (co-op): out of the game until the next round starts (respawn).
var dead := false
## Seconds a downed player has left before bleeding out.
var bleed_left := 0.0
## Seconds a teammate has held interact on this downed player.
var revive_progress := 0.0
## Seconds the last revive hold still counts for (holds arrive every frame, or over the network
## ten times a second).
var _revive_grace := 0.0
## A teammate on another device, shown where the network says (Net): nothing here simulates it.
## Set before adding the player to the tree.
var puppet := false
## The network peer whose device runs this player (1: the host).
var peer_id := 1
## Shots fired so far: teammates' devices play a shot for each new one.
var shots := 0
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _net_pitch := 0.0
var _net_seen_shots := -1
var _net_has_pos := false
## The figure teammates see (not built for the local player).
var body_root: Node3D = null


func _ready() -> void:
	Game.register_player(self)
	collision_layer = 16
	collision_mask = 1 | 2 | 4 | 64

	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.9
	add_child(col)

	head = Node3D.new()
	head.position.y = 1.62
	add_child(head)
	camera = Camera3D.new()
	camera.fov = BASE_FOV
	camera.far = float(Game.graphics.get("view_distance", 4000.0))
	camera.near = 0.05
	camera.current = is_local
	head.add_child(camera)

	viewmodel = Node3D.new()
	viewmodel.visible = is_local
	camera.add_child(viewmodel)
	gun_root = Node3D.new()
	viewmodel.add_child(gun_root)
	var cfg_text := FileAccess.get_file_as_string("res://data/weapon_models.json")
	var parsed: Variant = JSON.parse_string(cfg_text)
	if parsed is Dictionary:
		model_cfg = parsed
	_make_knife_model()
	gun_mesh = MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.08, 0.12, 0.5)
	gun_mesh.mesh = gm
	gun_mat = StandardMaterial3D.new()
	gun_mesh.material_override = gun_mat
	gun_mesh.position = Vector3(0.22, -0.2, -0.45)
	gun_root.add_child(gun_mesh)
	var grip := MeshInstance3D.new()
	var grm := BoxMesh.new()
	grm.size = Vector3(0.06, 0.16, 0.08)
	grip.mesh = grm
	grip.material_override = gun_mat
	grip.position = Vector3(0, -0.11, 0.12)
	gun_mesh.add_child(grip)
	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1, 0.75, 0.3)
	muzzle_light.light_energy = 3.0
	muzzle_light.omni_range = 6.0
	muzzle_light.position = Vector3(0.22, -0.15, -0.8)
	muzzle_light.visible = false
	viewmodel.add_child(muzzle_light)

	if not puppet:
		give_weapon("m1911")
	if is_local and Game.touch_mode:
		add_child(TouchControls.new(self))
	elif is_local:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_build_body()
	# Teammates walking up to this player while it is down can revive it.
	InteractArea.create(self, Vector3(2.4, 2.0, 2.4), Vector3(0, 0.9, 0))


func _exit_tree() -> void:
	Game.unregister_player(self)


## P1-P4.
## The player's gamer tag: from the host's roster online, this device's own tag alone, else P1-P4.
func player_name() -> String:
	var n := ""
	if Game.net.is_online():
		n = Game.net.name_of_slot(slot)
	elif slot == 0 and Game.players.size() <= 1:
		n = Game.comms.gamer_tag
	return n if n != "" else "P%d" % (slot + 1)


## The figure teammates see: a body and head in this player's colour, a gun, and their name.
func _build_body() -> void:
	body_root = Node3D.new()
	add_child(body_root)
	var col := Game.player_color(slot)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.12, 0.14)
	var parts := [
		[Vector3(0.5, 0.7, 0.3), Vector3(0, 1.15, 0), mat],
		[Vector3(0.22, 0.8, 0.24), Vector3(-0.13, 0.4, 0), dark],
		[Vector3(0.22, 0.8, 0.24), Vector3(0.13, 0.4, 0), dark],
		[Vector3(0.3, 0.3, 0.3), Vector3(0, 1.65, 0), mat],
		[Vector3(0.08, 0.1, 0.55), Vector3(0.2, 1.3, -0.35), dark],
	]
	for part: Array in parts:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = part[0]
		m.mesh = b
		m.material_override = part[2]
		m.position = part[1]
		body_root.add_child(m)
	var tag := Label3D.new()
	tag.text = player_name()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 48
	tag.pixel_size = 0.004
	tag.modulate = col
	tag.outline_size = 10
	tag.position = Vector3(0, 2.1, 0)
	body_root.add_child(tag)


# ---------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if not is_local or Game.touch_mode:
		return  # on touch, touch_controls.gd turns the view; the mouse events a touch makes are ignored
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		apply_look(event.relative, MOUSE_SENS)
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			switch_weapon()
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Turns the view by a mouse move or a finger drag (radians per unit of `relative`); slower while aiming.
func apply_look(relative: Vector2, sens: float) -> void:
	sens *= 0.6 if aiming else 1.0
	rotate_y(-relative.x * sens)
	head.rotate_x(-relative.y * sens)
	head.rotation.x = clampf(head.rotation.x, deg_to_rad(-88), deg_to_rad(88))


# ---------------------------------------------------------------- movement
func _physics_process(delta: float) -> void:
	if puppet:
		_puppet_step(delta)
		return
	if is_local:
		ctl.poll_local()
		if Game.comms.typing:
			ctl.clear()  # typing a chat message: the keys are words, not moves
	if dead:
		ctl.end_frame()
		return
	if not is_on_floor():
		velocity.y -= gravity * delta

	var input := Vector2.ZERO
	if not downed:
		input = ctl.move
		if ctl.just("jump") and is_on_floor():
			velocity.y = JUMP_VELOCITY
		if ctl.just("switch_weapon"):
			switch_weapon()
		elif ctl.just("weapon_1"):
			_select(0)
		elif ctl.just("weapon_2"):
			_select(1)

	aiming = ctl.is_held("aim") and not downed and reloading <= 0.0
	# Flood water (lower level): slower, and no sprinting.
	var water := Game.water_speed(global_position)
	var sprinting := ctl.is_held("sprint") and input.y < 0.0 and not aiming and water >= 1.0
	var speed := (AIM_SPEED if aiming else (SPRINT_SPEED if sprinting else WALK_SPEED)) * water
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	velocity.x = lerpf(velocity.x, dir.x * speed, clampf(ACCEL * delta, 0, 1))
	velocity.z = lerpf(velocity.z, dir.z * speed, clampf(ACCEL * delta, 0, 1))
	move_and_slide()

	_update_weapons(delta, sprinting)
	_update_view(delta, input.length() > 0.1 and is_on_floor(), sprinting)
	_update_health(delta)
	_update_interaction(delta)
	_update_body(delta)
	if not is_local:
		ctl.end_frame()


# ---------------------------------------------------------------- weapons
func _w() -> Dictionary:
	return weapons[current] if current < weapons.size() else {}


func _update_weapons(delta: float, sprinting: bool) -> void:
	fire_cooldown -= delta
	melee_cooldown -= delta
	muzzle_timer -= delta
	if muzzle_light.visible and muzzle_timer <= 0.0:
		muzzle_light.visible = false
	if downed or weapons.is_empty():
		return

	var w := _w()
	var d: Dictionary = W.DATA[w["id"]]
	if reloading > 0.0:
		var before := 1.0 - reloading / reload_total
		reloading -= delta
		_play_reload_sounds(w["id"], before, 1.0 - maxf(reloading, 0.0) / reload_total)
		if reloading <= 0.0:
			var need: int = W.max_mag(w["id"], w["upgraded"]) - int(w["mag"])
			var take := mini(need, int(w["reserve"]))
			w["mag"] += take
			w["reserve"] -= take
			_refresh_hud()

	if ctl.just("melee") and melee_cooldown <= 0.0:
		_melee()
		return
	if ctl.just("reload"):
		start_reload()

	var wants_fire := ctl.is_held("fire") if d["auto"] else ctl.just("fire")
	if wants_fire and ctl.can_fire and not sprinting:
		_try_fire(w, d)


func _try_fire(w: Dictionary, d: Dictionary) -> void:
	if reloading > 0.0 or fire_cooldown > 0.0:
		return
	if int(w["mag"]) <= 0:
		start_reload()
		return
	w["mag"] -= 1
	shots += 1
	if is_local:
		Game.audio.play_weapon(w["id"], "fire")
	var rate := 1.33 if perks.has("rapid_fire") else 1.0
	fire_cooldown = 60.0 / (float(d["rpm"]) * rate)
	if gun_anim and fire_frames.size() == 2:
		# NZ:P speed (10 frames a second), squeezed to fit before the next shot.
		fire_elapsed = 0.0
		fire_duration = minf((float(fire_frames[1]) - float(fire_frames[0])) / 10.0, fire_cooldown)
	var spread: float = d["spread"]
	if aiming and int(d["pellets"]) == 1:
		spread *= 0.25
	for i in int(d["pellets"]):
		_shoot_ray(d, w["upgraded"], spread)
	muzzle_light.visible = true
	muzzle_timer = 0.05
	recoil = minf(recoil + 0.04, 0.12)
	head.rotation.x += deg_to_rad(0.35 if int(d["pellets"]) == 1 else 1.2)
	_refresh_hud()
	if int(w["mag"]) <= 0:
		start_reload()


func _shoot_ray(d: Dictionary, upgraded: bool, spread_deg: float) -> void:
	var t := camera.global_transform
	var s := deg_to_rad(spread_deg)
	var dir := -t.basis.z
	dir = dir.rotated(t.basis.x, randf_range(-s, s)).rotated(t.basis.y, randf_range(-s, s))
	var q := PhysicsRayQueryParameters3D.create(t.origin, t.origin + dir * 150.0, 1 | 2 | 128)  # 128: crawlers' hitboxes
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var mult := 2.0 if upgraded else 1.0
	if d.has("splash"):
		Game.explode(hit["position"], d["splash"], float(d["splash_damage"]) * mult, self)
		_spawn_impact(hit["position"], Color(0.3, 1.0, 0.5), 0.5)
	var col: Object = hit["collider"]
	if col and col.has_meta("hit_owner"):
		col = col.get_meta("hit_owner")  # a crawler's lying hitbox
	if col and col.has_method("take_damage"):
		var region := "body"
		if col.has_method("hit_region"):
			region = col.hit_region(hit["position"])
		elif hit["position"].y > col.global_position.y + (col.head_height if "head_height" in col else 1.42):
			region = "head"
		var headshot := region == "head"
		var dmg := float(d["damage"]) * mult * (float(d["head"]) if headshot else 1.0)
		col.take_damage(dmg, headshot, false, self)
		if region == "legs" and col.has_method("leg_hit"):
			col.leg_hit(dmg)  # enough to the legs and it crawls (if it lived)
		if Game.hud and is_local:
			Game.hud.hitmarker(headshot)
	else:
		_spawn_impact(hit["position"], Color(1, 0.85, 0.5), 0.06)


func _spawn_impact(pos: Vector3, color: Color, size: float) -> void:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	m.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	m.material_override = mat
	get_tree().current_scene.add_child(m)
	m.global_position = pos
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE * 0.1, 0.25)
	tw.tween_callback(m.queue_free)


func _melee() -> void:
	var fwd := -global_transform.basis.z
	var best: Node3D = null
	var best_d := MELEE_RANGE
	for z in get_tree().get_nodes_in_group("zombies"):
		var to: Vector3 = z.global_position - global_position
		to.y = 0.0
		var dist := to.length()
		if dist < best_d and fwd.dot(to.normalized()) > 0.4:
			best = z
			best_d = dist
	# As in NZ:P: a zombie in reach gets the lunging stab and a flesh hit; otherwise a quick
	# slash, which clangs if it meets a wall and whooshes through the air if not.
	var k: Dictionary = model_cfg.get("knife", {})
	var move: Dictionary = k.get("lunge" if best else "slash", {"frames": [0, 3], "time": 0.45})
	_start_knife(move["frames"], float(move["time"]))
	if not is_local:
		pass
	elif best:
		Game.audio.play("knife_hit_body")
	else:
		var t := camera.global_transform
		var q := PhysicsRayQueryParameters3D.create(t.origin, t.origin - t.basis.z * MELEE_RANGE, 1 | 2)
		q.exclude = [get_rid()]
		var wall := not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		Game.audio.play("knife_hit_wall" if wall else "knife_swing")
	if best:
		best.take_damage(MELEE_DAMAGE, false, true, self)
		if Game.hud and is_local:
			Game.hud.hitmarker(false)


func start_reload() -> void:
	if weapons.is_empty() or reloading > 0.0:
		return
	var w := _w()
	if int(w["mag"]) >= W.max_mag(w["id"], w["upgraded"]) or int(w["reserve"]) <= 0:
		return
	var time: float = W.DATA[w["id"]]["reload"]
	if perks.has("fast_hands"):
		time *= 0.5
	reloading = time
	reload_total = time
	var missing: int = mini(W.max_mag(w["id"], w["upgraded"]) - int(w["mag"]), int(w["reserve"]))
	reload_shells = clampi(missing, 1, 4)
	_play_reload_sounds(w["id"], -1.0, 0.0)


func switch_weapon() -> void:
	if weapons.size() > 1:
		_select((current + 1) % weapons.size())


func _select(i: int) -> void:
	if i < weapons.size() and i != current:
		current = i
		reloading = 0.0
		fire_cooldown = 0.35
		_refresh_gun()


func give_weapon(id: String) -> void:
	if puppet:
		Game.net.call_owner(self, "give_weapon", [id])
		return
	for i in weapons.size():
		if weapons[i]["id"] == id:
			refill_ammo(id)
			_select(i)
			return
	var entry := {"id": id, "mag": W.max_mag(id, false), "reserve": W.max_reserve(id, false), "upgraded": false}
	if weapons.size() < 2:
		weapons.append(entry)
		current = weapons.size() - 1
	else:
		weapons[current] = entry
	reloading = 0.0
	fire_cooldown = 0.35
	_refresh_gun()


func has_weapon(id: String) -> bool:
	for w in weapons:
		if w["id"] == id:
			return true
	return false


func is_upgraded(id: String) -> bool:
	for w in weapons:
		if w["id"] == id:
			return w["upgraded"]
	return false


func current_weapon_id() -> String:
	return "" if weapons.is_empty() else String(_w()["id"])


func ammo_full(id: String) -> bool:
	for w in weapons:
		if w["id"] == id:
			return int(w["reserve"]) >= W.max_reserve(id, w["upgraded"]) and int(w["mag"]) >= W.max_mag(id, w["upgraded"])
	return false


func refill_ammo(id: String) -> void:
	if puppet:
		Game.net.call_owner(self, "refill_ammo", [id])
		return
	for w in weapons:
		if w["id"] == id:
			w["mag"] = W.max_mag(id, w["upgraded"])
			w["reserve"] = W.max_reserve(id, w["upgraded"])
	_refresh_hud()


func refill_all_ammo() -> void:
	if puppet:
		Game.net.call_owner(self, "refill_all_ammo", [])
		return
	for w in weapons:
		w["reserve"] = W.max_reserve(w["id"], w["upgraded"])
	_refresh_hud()


func upgrade_current() -> void:
	if puppet:
		Game.net.call_owner(self, "upgrade_current", [])
		return
	if weapons.is_empty():
		return
	var w := _w()
	w["upgraded"] = true
	w["mag"] = W.max_mag(w["id"], true)
	w["reserve"] = W.max_reserve(w["id"], true)
	reloading = 0.0
	_refresh_gun()


func _refresh_gun() -> void:
	if weapons.is_empty():
		return
	var w := _w()
	var c: Color = W.DATA[w["id"]]["color"]
	gun_mat.albedo_color = c
	gun_mat.emission_enabled = w["upgraded"]
	gun_mat.emission = Color(0.6, 0.2, 1.0)
	gun_mat.emission_energy_multiplier = 1.2
	var long := 0.5
	match w["id"]:
		"m1911", "python":
			long = 0.28
		"barrett", "m60", "m14":
			long = 0.8
		"double_barrel", "remington", "spas12", "ak47":
			long = 0.65
	(gun_mesh.mesh as BoxMesh).size = Vector3(0.08, 0.12, long)
	_refresh_gun_model(w["id"], w["upgraded"])
	_refresh_hud()


## Builds the hidden knife model from data/weapon_models.json "knife", framed like the guns.
func _make_knife_model() -> void:
	var k: Dictionary = model_cfg.get("knife", {})
	var path: String = k.get("scene", "")
	if path == "" or not ResourceLoader.exists(path):
		return
	knife_model = (load(path) as PackedScene).instantiate()
	knife_model.visible = false
	viewmodel.add_child(knife_model)
	var fit := tan(deg_to_rad(BASE_FOV) * 0.5) / tan(deg_to_rad(float(k.get("source_fov", BASE_FOV))) * 0.5)
	var size := float(k.get("scale", 30.0))
	knife_model.scale = Vector3(size * fit, size * fit, size)
	knife_model.position = _vec3(k.get("position", [0, 0, 0]))
	for mi in knife_model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s) as BaseMaterial3D
			if mat:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	var players := knife_model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		knife_anim = players[0]
		knife_anim.play(knife_anim.get_animation_list()[0])
		knife_anim.pause()


## Starts a knife move: NZ:P frames [first, last] over `time` seconds. The gun is put away
## until it ends, and the next knife or shot waits for it.
func _start_knife(frames: Array, time: float) -> void:
	melee_cooldown = time
	fire_cooldown = maxf(fire_cooldown, time)
	knife_frames = frames
	knife_time = time
	knife_elapsed = 0.0
	if knife_model == null:
		return
	knife_model.visible = true
	gun_root.visible = false
	_update_knife(0.0)


## Plays the knife move along, then hides the knife and brings the gun back.
func _update_knife(delta: float) -> void:
	if knife_elapsed < 0.0:
		return
	knife_elapsed += delta
	if knife_elapsed >= knife_time:
		knife_elapsed = -1.0
		if knife_model:
			knife_model.visible = false
		gun_root.visible = true
		return
	if knife_anim:
		var f := lerpf(float(knife_frames[0]), float(knife_frames[1]), knife_elapsed / knife_time)
		knife_anim.seek(f / 10.0, true)


## Shows the NZ:P model for this weapon (data/weapon_models.json), or the box gun if it has none.
func _refresh_gun_model(id: String, upgraded: bool) -> void:
	var models: Dictionary = model_cfg.get("models", {})
	var entry: Dictionary = models.get(id, {})
	var scene_path: String = entry.get("scene", "")
	var builder: String = entry.get("builder", "")
	var model_key := scene_path if builder == "" else "builder:" + builder
	var cfg: Dictionary = model_cfg.get("default", {}).duplicate()
	cfg.merge(entry, true)
	if model_key != gun_model_scene:
		if gun_model:
			gun_model.queue_free()
			gun_model = null
		gun_model_scene = model_key
		if builder == "ray_gun":
			gun_model = RayGunModel.build()
			gun_root.add_child(gun_model)
		elif scene_path != "" and ResourceLoader.exists(scene_path):
			gun_model = (load(scene_path) as PackedScene).instantiate()
			gun_root.add_child(gun_model)
	muzzle_light.light_color = Color.html(String(cfg.get("muzzle_color", "#ffbf4d")))
	gun_mesh.visible = gun_model == null
	gun_anim = null
	reload_frames = cfg.get("reload_frames", [])
	reload_loop = cfg.get("reload_loop", [])
	fire_frames = cfg.get("fire_frames", [])
	fire_elapsed = -1.0
	if gun_model:
		var players := gun_model.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty() and reload_frames.size() == 2:
			gun_anim = players[0]
			gun_anim.play(gun_anim.get_animation_list()[0])
			gun_anim.pause()
			gun_anim_posed = false
	if gun_model == null:
		aim_offset = Vector3(-0.22, 0.08, 0.12)
		muzzle_light.position = Vector3(0.22, -0.15, -0.8)
		return
	# Squeeze sideways and up/down so the gun fills the screen as it did at its own field of view.
	var fit := tan(deg_to_rad(BASE_FOV) * 0.5) / tan(deg_to_rad(float(cfg.get("source_fov", BASE_FOV))) * 0.5)
	var size := float(cfg.get("scale", 30.0))
	gun_model.scale = Vector3(size * fit, size * fit, size)
	gun_model.position = _vec3(cfg.get("position", [0, 0, 0]))
	# Front sight in camera space: aiming moves it onto the crosshair, the muzzle flash sits there.
	# Animated models carry a "Sight" marker; the mesh of a skinned model is not in its resting pose.
	var marker := gun_model.find_child("Sight", true, false) as Node3D
	var sight := gun_model.position + gun_model.scale * (marker.position if marker else _front_sight(gun_model))
	aim_offset = Vector3(-sight.x, -sight.y, 0.0) + _vec3(cfg.get("aim_position", [0, 0, 0]))
	muzzle_light.position = sight + _vec3(cfg.get("muzzle", [0, 0, 0]))
	# Pixel-art textures stay crisp; Pack-a-Punch adds a purple glow over the model.
	var glow: StandardMaterial3D = null
	if upgraded:
		glow = StandardMaterial3D.new()
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(0.45, 0.12, 0.8, 0.18)
	for mi in gun_model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.material_overlay = glow
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s) as BaseMaterial3D
			if mat:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS


## Poses the gun model: its NZ:P reload while reloading, its shot just after firing, else its
## resting pose (frame 0).
func _update_gun_anim(delta: float) -> void:
	if gun_anim == null:
		return
	if reloading > 0.0 and reload_total > 0.0:
		fire_elapsed = -1.0
		gun_anim.seek(_reload_frame(1.0 - reloading / reload_total) / 10.0, true)
		gun_anim_posed = false
	elif fire_elapsed >= 0.0 and fire_elapsed < fire_duration:
		var a := float(fire_frames[0])
		var b := float(fire_frames[1])
		gun_anim.seek(lerpf(a, b, fire_elapsed / fire_duration) / 10.0, true)
		fire_elapsed += delta
		gun_anim_posed = false
	elif not gun_anim_posed:
		fire_elapsed = -1.0
		gun_anim.seek(0.0, true)
		gun_anim_posed = true


## Plays the reload sounds whose moment falls after progress `from` and up to `to` (0 to 1).
func _play_reload_sounds(weapon_id: String, from: float, to: float) -> void:
	if not is_local:
		return
	var frames := reload_frames
	var loop := reload_loop
	if frames.size() != 2:
		frames = Game.audio.reload_timeline(weapon_id)
		loop = []
	if frames.size() != 2:
		return
	for e in Game.audio.reload_events(weapon_id):
		for t in reload_sound_times(float(e[0]), frames, loop, reload_shells):
			if t > from and t <= to:
				Game.audio.play(e[1])


## When (0 to 1 through the reload) NZ:P frame `frame` is shown, matching _reload_frame:
## frames runs [start, end]; a frame inside the shell loop comes once per shell. Empty if the
## reload never shows that frame.
static func reload_sound_times(frame: float, frames: Array, loop: Array, shells: int) -> Array[float]:
	var a := float(frames[0])
	var b := float(frames[1])
	var out: Array[float] = []
	if frame < a or frame > b:
		return out
	if loop.size() != 2:
		out.append((frame - a) / (b - a))
		return out
	var la := float(loop[0])
	var lb := float(loop[1])
	var lead := la - a
	var each := lb - la
	var total := lead + each * shells + (b - lb)
	if frame < la:
		out.append((frame - a) / total)
	elif frame < lb:
		for k in shells:
			out.append((lead + each * k + frame - la) / total)
	else:
		out.append((lead + each * shells + frame - lb) / total)
	return out


## NZ:P frame for a reload `progress` (0 to 1) of the way through. With a shell loop, the
## frames run start -> loop start, the loop once per shell, then loop end -> end.
func _reload_frame(progress: float) -> float:
	var a := float(reload_frames[0])
	var b := float(reload_frames[1])
	if reload_loop.size() != 2:
		return lerpf(a, b, progress)
	var la := float(reload_loop[0])
	var lb := float(reload_loop[1])
	var lead := la - a
	var each := lb - la
	var total := lead + each * reload_shells + (b - lb)
	var f := progress * total
	if f < lead:
		return a + f
	f -= lead
	if f < each * reload_shells:
		return la + fmod(f, each)
	return lb + (f - each * reload_shells)


## Highest point of the front tenth of the model (the barrel end), in the model's own space.
static func _front_sight(model: Node3D) -> Vector3:
	var verts := PackedVector3Array()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			verts.append_array(m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	if verts.is_empty():
		return Vector3.ZERO
	var min_z := INF
	var max_z := -INF
	for v in verts:
		min_z = minf(min_z, v.z)
		max_z = maxf(max_z, v.z)
	var cut := min_z + (max_z - min_z) * 0.1
	var best := Vector3(0, -INF, 0)
	for v in verts:
		if v.z <= cut and v.y > best.y:
			best = v
	return best


static func _vec3(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and a.size() == 3 else Vector3.ZERO


func _refresh_hud() -> void:
	if Game.hud == null or weapons.is_empty() or not is_local:
		return
	var w := _w()
	Game.hud.set_weapon(W.display_name(w["id"], w["upgraded"]), int(w["mag"]), int(w["reserve"]), w["upgraded"])


# ---------------------------------------------------------------- view
func _update_view(delta: float, moving: bool, sprinting: bool) -> void:
	camera.fov = lerpf(camera.fov, AIM_FOV if aiming else BASE_FOV, clampf(12.0 * delta, 0, 1))
	recoil = maxf(recoil - delta * 0.6, 0.0)
	if moving:
		bob_time += delta * (11.0 if sprinting else 7.5)
	var bob := Vector3(sin(bob_time) * 0.012, abs(cos(bob_time)) * 0.012, 0) if moving else Vector3.ZERO
	var target := aim_offset if aiming else Vector3.ZERO
	target += bob + Vector3(0, 0, recoil)
	# Guns with an NZ:P reload animation don't also dip and tilt.
	var tilt := reloading > 0.0 and gun_anim == null
	if tilt:
		target += Vector3(0, -0.12, 0)
	if sprinting:
		target += Vector3(-0.05, -0.05, 0)
	viewmodel.position = viewmodel.position.lerp(target, clampf(16.0 * delta, 0, 1))
	viewmodel.rotation.x = lerpf(viewmodel.rotation.x, -0.6 if tilt else 0.0, clampf(10.0 * delta, 0, 1))
	_update_gun_anim(delta)
	_update_knife(delta)
	var target_h := 0.45 if downed else 1.62
	head.position.y = lerpf(head.position.y, target_h, clampf(6.0 * delta, 0, 1))


## The network: a teammate (by_slot) is holding interact on us, from their device.
func net_revive_hold(by_slot: int, delta: float) -> void:
	var by := Game.net.player_by_slot(by_slot)
	if by:
		hold_interact(by, delta)


## What teammates' devices need to show this player (and what the host needs to sell to it).
func net_state() -> Dictionary:
	return {"p": global_position, "y": rotation.y, "x": head.rotation.x, "d": downed, "dd": dead,
		"bl": bleed_left, "rv": revive_progress, "hp": health, "mh": max_health, "w": weapons.duplicate(true),
		"c": current, "pk": perks.keys(), "sr": self_revives, "f": shots, "a": aiming}


## A teammate's latest state, from the network. The host notes them going down or getting up.
func net_apply(st: Dictionary) -> void:
	_net_pos = st["p"]
	_net_yaw = st["y"]
	_net_pitch = st["x"]
	if not _net_has_pos:
		_net_has_pos = true
		global_position = _net_pos
		rotation.y = _net_yaw
	var was_down := downed
	var was_dead := dead
	downed = st["d"]
	dead = st["dd"]
	bleed_left = st["bl"]
	revive_progress = st["rv"]
	health = st["hp"]
	max_health = st["mh"]
	weapons = st["w"]
	current = st["c"]
	perks = {}
	for k: String in st["pk"]:
		perks[k] = true
	self_revives = st["sr"]
	aiming = st["a"]
	visible = not dead
	collision_layer = 0 if dead else 16
	var f: int = st["f"]
	if _net_seen_shots >= 0 and f > _net_seen_shots and not weapons.is_empty() and current < weapons.size():
		Game.audio.play_weapon_at(String(weapons[current]["id"]), "fire", global_position + Vector3(0, 1.4, 0))
	_net_seen_shots = f
	if (downed and not was_down) or (dead and not was_dead):
		Game.on_player_down(self)
	elif was_down and not downed and not dead:
		Game.on_player_revived(self)
	elif was_dead != dead or was_down != downed:
		Game.players_changed.emit()


## A teammate's figure glides to where the network last put it.
func _puppet_step(delta: float) -> void:
	if not _net_has_pos:
		return
	var k := clampf(15.0 * delta, 0.0, 1.0)
	if global_position.distance_to(_net_pos) > 4.0:
		global_position = _net_pos
	else:
		global_position = global_position.lerp(_net_pos, k)
	rotation.y = lerp_angle(rotation.y, _net_yaw, k)
	head.rotation.x = lerpf(head.rotation.x, _net_pitch, k)
	_update_body(delta)


## Teammates' view of this player: lying on its side while downed.
func _update_body(delta: float) -> void:
	if body_root == null:
		return
	var lie := -PI * 0.5 if downed else 0.0
	body_root.rotation.z = lerpf(body_root.rotation.z, lie, clampf(6.0 * delta, 0, 1))
	body_root.position.y = lerpf(body_root.position.y, 0.3 if downed else 0.0, clampf(6.0 * delta, 0, 1))


# ---------------------------------------------------------------- health
func _update_health(delta: float) -> void:
	invulnerable -= delta
	if downed:
		_update_downed(delta)
		return
	regen_delay -= delta
	if regen_delay <= 0.0 and health < max_health:
		health = minf(health + 80.0 * delta, max_health)
	if Game.hud and is_local:
		Game.hud.set_damage(1.0 - health / float(max_health))


## Downed in co-op: bleeding out unless a teammate keeps holding interact on us long enough.
func _update_downed(delta: float) -> void:
	if bleed_left <= 0.0:
		return  # downed on a Second Chance self-revive, or the game is over
	_revive_grace -= delta
	if _revive_grace <= 0.0:
		revive_progress = 0.0  # the teammate let go
	else:
		bleed_left += delta  # no bleeding while being revived
	bleed_left -= delta
	if is_local and Game.hud:
		Game.hud.set_damage(1.0)
	if bleed_left <= 0.0:
		_bleed_out()


func take_hit(damage: int) -> void:
	if puppet:
		Game.net.call_owner(self, "take_hit", [damage])
		return
	if downed or invulnerable > 0.0 or Game.is_game_over or god_mode:
		return
	health -= damage
	regen_delay = float(Game.difficulty_value("regen_delay_seconds"))
	if health <= 0.0:
		_go_down()
	elif is_local:
		Game.audio.play("player_hurt")


func _go_down() -> void:
	reloading = 0.0
	aiming = false
	if perks.has("second_chance") and self_revives > 0:
		self_revives -= 1
		downed = true
		health = 0.0
		perks.clear()
		max_health = 100
		_refresh_perks()
		Game.message.emit("DOWN! Reviving...")
		await get_tree().create_timer(6.0).timeout
		downed = false
		health = max_health
		invulnerable = 3.0
		# Push nearby zombies back a little so you get a breather.
		for z in get_tree().get_nodes_in_group("zombies"):
			var away: Vector3 = z.global_position - global_position
			away.y = 0.0
			if away.length() < 4.0:
				z.global_position += away.normalized() * (4.0 - away.length())
	else:
		downed = true
		health = 0.0
		perks.clear()
		max_health = 100
		_refresh_perks()
		revive_progress = 0.0
		bleed_left = float(Game.coop_value("bleed_out_seconds")) if Game.players.size() > 1 else 0.0
		Game.on_player_down(self)


## Teammate `by` holds interact on us while we are down (interactable: get_prompt / hold_interact).
func get_prompt(by: Node) -> String:
	if by == self or not downed or dead or bleed_left <= 0.0:
		return ""
	var need := float(Game.coop_value("revive_seconds"))
	if revive_progress > 0.0:
		return "Reviving %s... %d%%" % [player_name(), int(100.0 * revive_progress / need)]
	return "Hold E to revive %s" % player_name()


func hold_interact(by: Node, delta: float) -> void:
	if by == self or not downed or dead or bleed_left <= 0.0:
		return
	if puppet:
		Game.net.call_owner(self, "net_revive_hold", [by.slot, delta])
		return
	_revive_grace = 0.3
	revive_progress += delta
	if revive_progress >= float(Game.coop_value("revive_seconds")):
		revive(by)


## Back on our feet (a teammate finished reviving us).
func revive(by: Node = null) -> void:
	if not downed:
		return
	downed = false
	bleed_left = 0.0
	revive_progress = 0.0
	health = max_health * float(Game.coop_value("revive_health"))
	invulnerable = 2.0
	Game.on_player_revived(self)


## Nobody revived us in time: out until the next round (Game._begin_round calls respawn).
func _bleed_out() -> void:
	downed = false
	dead = true
	visible = false
	collision_layer = 0
	velocity = Vector3.ZERO
	weapons.clear()
	interactables.clear()
	if is_local and Game.hud:
		Game.hud.set_prompt("")
	Game.on_player_down(self)


## Back in at the start of a round, beside a standing teammate, with a pistol and no perks.
func respawn() -> void:
	if not dead:
		return
	var floor_pts := int(Game.coop_value("respawn_points_floor"))
	if Game.is_authority() and points < floor_pts:
		Game.refund(floor_pts - points, self)
	if puppet:
		Game.net.call_owner(self, "respawn", [])
		return
	var mate: Node3D = Game.nearest_player(global_position)
	if mate:
		global_position = mate.global_position + Vector3(0.8, 0.2, 0.0)
	dead = false
	visible = true
	collision_layer = 16
	health = max_health
	invulnerable = 3.0
	give_weapon("m1911")
	Game.players_changed.emit()


func has_perk(id: String) -> bool:
	return perks.has(id)


func add_perk(id: String) -> void:
	if puppet:
		Game.net.call_owner(self, "add_perk", [id])
		return
	perks[id] = true
	if id == "tough_nut":
		max_health = 250
		health = 250
	_refresh_perks()


func _refresh_perks() -> void:
	if Game.hud and is_local:
		Game.hud.set_perks(perks.keys())


# ---------------------------------------------------------------- interaction
func add_interactable(n: Node) -> void:
	if not interactables.has(n):
		interactables.append(n)


func remove_interactable(n: Node) -> void:
	interactables.erase(n)


func _update_interaction(delta: float) -> void:
	focused = null
	var prompt := ""
	var best_d := INF
	for n in interactables.duplicate():
		if not is_instance_valid(n):
			interactables.erase(n)
			continue
		var p: String = n.get_prompt(self)
		if p == "":
			continue
		var d := global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			focused = n
			prompt = p
	if Game.hud and is_local:
		Game.hud.set_prompt(prompt if not downed else "")
	if focused == null or downed:
		return
	# A joiner's buys and rebuilds are done by the host (teammates are revived through their device).
	var by_host: bool = Game.net.is_client() and not "slot" in focused
	if ctl.just("interact") and focused.has_method("interact"):
		if by_host:
			Game.net.request_interact(focused)
		else:
			focused.interact(self)
	elif ctl.is_held("interact") and focused.has_method("hold_interact"):
		if by_host:
			Game.net.request_hold(focused, delta)
		else:
			focused.hold_interact(self, delta)
