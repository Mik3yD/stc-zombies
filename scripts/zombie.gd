extends CharacterBody3D
## Zombie: spawns outside a boarded window, tears the boards off, climbs in, then hunts the player.

## CRAWLING: through a window that opens over seats (the projection booth), clambering along the
## seats to a stair aisle.
enum State { APPROACH, BREAKING, CLIMBING, CHASE, DEAD, CRAWLING }

const ATTACK_RANGE := 1.3
const ATTACK_DAMAGE := 50
const ATTACK_COOLDOWN := 1.0
## Height above the feet where the head starts (bottom of the head mesh); hits above it are headshots.
const HEAD_HEIGHT := 1.42
const SPEEDS := {"walk": 1.2, "run": 3.2, "sprint": 4.6}
## Which model each zombie uses, its size, headshot height and animation names.
const MODELS_PATH := "res://data/zombie_models.json"
## Stepping up ledges, getting unstuck and the last zombie's speed.
const MOVEMENT_PATH := "res://data/zombie_movement.json"

## Shared by all zombies: data/zombie_models.json and the loaded model scenes.
static var _models_cfg: Dictionary = {}
static var _models_loaded := false
static var _scenes := {}
static var _flash_mat: StandardMaterial3D = null
## data/zombie_movement.json, loaded once.
static var _move: Dictionary = {}
## How many times zombies have stepped up, sidestepped, hopped and been sent back to the spawn
## queue (for tests and tuning).
static var unstick_counts := {"step": 0, "sidestep": 0, "hop": 0, "respawn": 0}
## One material per skin texture path, shared by every zombie wearing it.
static var _skin_mats := {}

var state: State = State.APPROACH
var barrier: Node3D
var health := 150
var speed := 1.2
var speed_type := "walk"
var agent: NavigationAgent3D
var attack_timer := 0.0
var board_timer := 1.0
var repath_timer := 0.0
## While CRAWLING: the end of the seats it is clambering along, then where it steps down into the aisle.
var crawl_to := Vector3.ZERO
var crawl_exit := Vector3.ZERO
var safe_velocity := Vector3.ZERO
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var skin_mat: StandardMaterial3D
var skin_color: Color
var head_mesh: MeshInstance3D
var flash_timer := 0.0
var groan_timer := 0.0
## Per-instance combat values; a boss overrides them (data/boss_rounds.json).
var attack_damage := ATTACK_DAMAGE
var attack_range := ATTACK_RANGE
## Headshot threshold for this body; a boss scales it with its size.
var head_height := HEAD_HEIGHT
## True for enemies that an Insta-Kill power-up must not one-shot.
var instakill_immune := false
## The imported model (null when the simple shapes are used instead).
var model: Node3D = null
var model_meshes: Array[MeshInstance3D] = []
var anim: AnimationPlayer = null
var anim_names := {}
var current_anim := ""
var skeleton: Skeleton3D = null
var head_bone := -1
var head_popped := false
## True while close enough to hit the player (plays the attack animation).
var attacking := false
## Getting unstuck: where it last made progress, how long since, and a sidestep in progress.
var progress_anchor := Vector3.ZERO
var stuck_time := 0.0
var sidestep_left := 0.0
var sidestep_dir := Vector3.ZERO
## True once it has become the round's last zombie and sped up.
var is_last := false


func setup(b: Node3D, hp: int, spd: String) -> void:
	barrier = b
	health = hp
	speed_type = spd
	speed = SPEEDS[spd] * randf_range(0.9, 1.1)


func _ready() -> void:
	add_to_group("zombies")
	if _move.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOVEMENT_PATH))
		_move = parsed if parsed is Dictionary else {"step_height": 0.5}
	collision_layer = 2
	collision_mask = 1 | 8

	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.9
	add_child(col)
	_build_body()

	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.6
	agent.target_desired_distance = 0.9
	agent.radius = 0.4
	agent.height = 1.8
	agent.max_speed = speed
	agent.avoidance_enabled = true
	agent.neighbor_distance = 3.0
	agent.velocity_computed.connect(func(v: Vector3): safe_velocity = v)
	add_child(agent)

	var lateral := barrier.global_transform.basis.x * randf_range(-1.2, 1.2)
	global_position = barrier.spawn_point() + lateral
	_face(barrier.outside_point() - global_position)
	board_timer = randf_range(0.6, 1.2)
	progress_anchor = global_position


## Uses a model from data/zombie_models.json; falls back to simple shapes if none loads.
func _build_body() -> void:
	var entry := _pick_model()
	if entry.is_empty() or not _build_model(entry):
		_build_shapes()


static func _load_models() -> Dictionary:
	if _models_loaded:
		return _models_cfg
	_models_loaded = true
	if not FileAccess.file_exists(MODELS_PATH):
		push_warning("Zombie: %s is missing, using simple shapes" % MODELS_PATH)
		return _models_cfg
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MODELS_PATH))
	if parsed is Dictionary:
		_models_cfg = parsed
	else:
		push_warning("Zombie: %s is not valid JSON, using simple shapes" % MODELS_PATH)
	return _models_cfg


## A random model entry; a boss overrides this.
func _pick_model() -> Dictionary:
	var list: Array = _load_models().get("models", [])
	if list.is_empty():
		return {}
	return list[randi() % list.size()]


func _build_model(entry: Dictionary) -> bool:
	var path := String(entry.get("scene", ""))
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	var scene: PackedScene = _scenes[path]
	if scene == null:
		push_warning("Zombie: can't load %s, using simple shapes" % path)
		return false
	model = scene.instantiate()
	model.scale = Vector3.ONE * float(entry.get("scale", 1.0))
	model.rotation.y = deg_to_rad(float(_models_cfg.get("yaw_degrees", 180.0)))
	add_child(model)
	head_height = float(entry.get("head_height", HEAD_HEIGHT))
	for n in model.find_children("*", "MeshInstance3D", true, false):
		model_meshes.append(n as MeshInstance3D)
	var skins: Array = entry.get("skins", [])
	if not skins.is_empty():
		var skin := _skin_material(String(skins[randi() % skins.size()]))
		if skin:
			for m in model_meshes:
				m.material_override = skin
	var skels := model.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		skeleton = skels[0]
		head_bone = skeleton.find_bone(String(entry.get("head_bone", "Head")))
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		anim = players[0]
		# Advanced by hand in _process, so the head can be hidden after each pose update.
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		# Roles in "random_roles" pick one of their clips per zombie; others take the first found.
		var roles: Dictionary = _models_cfg.get("animations", {})
		var random_roles: Array = _models_cfg.get("random_roles", [])
		for role in roles:
			var found: Array = []
			for clip in roles[role]:
				if anim.has_animation(clip):
					found.append(clip)
			if not found.is_empty():
				anim_names[role] = found[randi() % found.size()] if role in random_roles else found[0]
		for role in _models_cfg.get("looping", []):
			if anim_names.has(role):
				anim.get_animation(anim_names[role]).loop_mode = Animation.LOOP_LINEAR
		_play("idle")
	return true


## Pixel-sharp material for a skin texture, or null if it can't be loaded.
static func _skin_material(path: String) -> StandardMaterial3D:
	if _skin_mats.has(path):
		return _skin_mats[path]
	var mat: StandardMaterial3D = null
	if ResourceLoader.exists(path):
		mat = StandardMaterial3D.new()
		mat.albedo_texture = load(path)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		mat.roughness = 1.0
	else:
		push_warning("Zombie: skin %s is missing, keeping the model's own" % path)
	_skin_mats[path] = mat
	return mat


func _play(role: String) -> void:
	if anim == null or not anim_names.has(role):
		return
	var clip: String = anim_names[role]
	if clip == current_anim:
		return
	current_anim = clip
	anim.play(clip, 0.2)


func _set_flash(on: bool) -> void:
	if model == null:
		if skin_mat:
			skin_mat.albedo_color = Color(0.9, 0.2, 0.2) if on else skin_color
		return
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.albedo_color = Color(0.9, 0.1, 0.1, 0.55)
	for m in model_meshes:
		m.material_overlay = _flash_mat if on else null


func _process(delta: float) -> void:
	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0:
			_set_flash(false)
	if anim == null:
		return
	match state:
		State.DEAD:
			_play("death")
		State.CLIMBING:
			_play("climb")
		State.CRAWLING:
			_play("crawl" if anim_names.has("crawl") else "climb")
		State.BREAKING:
			_play("break" if anim_names.has("break") else "attack")
		_:
			if attacking:
				_play("attack")
			elif Vector2(velocity.x, velocity.z).length() < 0.1:
				_play("idle")
			else:
				_play(speed_type if anim_names.has(speed_type) else ("walk" if speed_type == "walk" else "run"))
	anim.advance(delta)
	if head_popped and head_bone >= 0:
		skeleton.set_bone_pose_scale(head_bone, Vector3.ONE * 0.001)


## The original look, used when no model loads.
func _build_shapes() -> void:
	skin_color = Color(0.35, 0.45, 0.3).lerp(Color(0.45, 0.42, 0.35), randf())
	skin_mat = StandardMaterial3D.new()
	skin_mat.albedo_color = skin_color
	var shirt := StandardMaterial3D.new()
	shirt.albedo_color = Color.from_hsv(randf(), 0.35, randf_range(0.15, 0.45))

	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.28
	tm.height = 1.15
	torso.mesh = tm
	torso.material_override = shirt
	torso.position.y = 1.0
	add_child(torso)

	var legs := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.42, 0.55, 0.25)
	legs.mesh = lm
	var pants := StandardMaterial3D.new()
	pants.albedo_color = Color(0.12, 0.12, 0.16)
	legs.material_override = pants
	legs.position.y = 0.28
	add_child(legs)

	head_mesh = MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.19
	hm.height = 0.4
	head_mesh.mesh = hm
	head_mesh.material_override = skin_mat
	head_mesh.position.y = 1.62
	add_child(head_mesh)

	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(1, 0.6, 0.1)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1, 0.55, 0.05)
	eye_mat.emission_energy_multiplier = 4.0
	for side in [-1, 1]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.035
		em.height = 0.07
		eye.mesh = em
		eye.material_override = eye_mat
		eye.position = Vector3(0.07 * side, 0.04, -0.17)
		head_mesh.add_child(eye)

	# Arms reaching forward (-Z is forward).
	for side in [-1, 1]:
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.11, 0.11, 0.6)
		arm.mesh = am
		arm.material_override = skin_mat
		arm.position = Vector3(0.3 * side, 1.32, -0.3)
		add_child(arm)


func _physics_process(delta: float) -> void:
	if state == State.DEAD or state == State.CLIMBING:
		return
	if Game.player == null:
		return
	if state == State.CRAWLING:
		_do_crawl(delta)
		return

	if global_position.y < -10.0:
		Game.on_zombie_lost(self)
		state = State.DEAD
		queue_free()
		return

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.5

	attack_timer -= delta
	_check_last_zombie()
	match state:
		State.APPROACH:
			_do_approach()
		State.BREAKING:
			_do_breaking(delta)
		State.CHASE:
			_do_chase(delta)
	if sidestep_left > 0.0 and (state == State.APPROACH or state == State.CHASE) and not attacking:
		sidestep_left -= delta
		velocity.x = sidestep_dir.x * minf(speed, 2.0)
		velocity.z = sidestep_dir.z * minf(speed, 2.0)
	var wanted := Vector3(velocity.x, 0.0, velocity.z)
	move_and_slide()
	if state == State.APPROACH or state == State.CHASE:
		_step_up(wanted)
		_check_stuck(delta)


## The round's last zombie (once no more are left to spawn) speeds up to last_zombie_speed.
func _check_last_zombie() -> void:
	if is_last or "boss_name" in self or Game.to_spawn > 0 or Game.zombies_alive != 1:
		return
	is_last = true
	var fast: String = _move.get("last_zombie_speed", "sprint")
	speed_type = fast
	speed = SPEEDS.get(fast, SPEEDS["sprint"])
	if agent:
		agent.max_speed = speed


## Steps up onto a ledge up to step_height high when walking into it (a CharacterBody3D only
## slides up slopes). The theatre's seat risers are 0.45 m, and the navmesh lets paths cross ledges
## up to 0.25 m, so without this a zombie could follow its path into a ledge and stop there.
func _step_up(wanted: Vector3) -> void:
	if not is_on_wall() or wanted.length() < 0.1:
		return
	var h := float(_move.get("step_height", 0.5))
	var up := Vector3(0, h, 0)
	var ahead := wanted.normalized() * 0.3
	if test_move(global_transform, up):
		return  # no headroom
	if test_move(global_transform.translated(up), ahead):
		return  # too tall: still blocked at step height
	global_position += up + ahead
	unstick_counts["step"] += 1
	velocity.y = 0.0
	apply_floor_snap()


## Gets a zombie unstuck if it stops making progress (see data/zombie_movement.json): first a
## sidestep and a new path, then a hop to its next path point (or back to its window), and as a
## last resort, far from the player and off screen, back into the spawn queue.
func _check_stuck(delta: float) -> void:
	var player_d := global_position.distance_to(Game.player.global_position)
	if attacking or player_d < float(_move.get("near_player", 2.5)) 			or global_position.distance_to(progress_anchor) > float(_move.get("progress_distance", 0.5)):
		progress_anchor = global_position
		stuck_time = 0.0
		return
	var before := stuck_time
	stuck_time += delta
	var side_at := float(_move.get("sidestep_after", 1.5))
	var hop_at := float(_move.get("hop_after", 5.0))
	var respawn_at := float(_move.get("respawn_after", 10.0))
	if before < side_at and stuck_time >= side_at:
		var fwd := Vector3(velocity.x, 0, velocity.z)
		if fwd.length() < 0.1:
			fwd = -global_transform.basis.z
		sidestep_dir = fwd.normalized().cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
		sidestep_left = float(_move.get("sidestep_time", 0.6))
		repath_timer = 0.0
		unstick_counts["sidestep"] += 1
	elif before < hop_at and stuck_time >= hop_at:
		_hop()
	elif stuck_time >= respawn_at and player_d >= float(_move.get("respawn_min_distance", 8.0)) 			and not "boss_name" in self and not _on_screen():
		state = State.DEAD
		unstick_counts["respawn"] += 1
		Game.on_zombie_lost(self)
		queue_free()


## Hops to the next point on its path (as if it climbed over whatever stopped it), or, before it
## has got in, straight to the outside of its window.
func _hop() -> void:
	var to: Vector3
	if state == State.APPROACH:
		to = barrier.outside_point()
	else:
		to = agent.get_next_path_position()
		if to.distance_to(global_position) > float(_move.get("hop_max", 2.0)):
			var map := get_world_3d().navigation_map
			to = NavigationServer3D.map_get_closest_point(map, global_position)
	global_position = to + Vector3(0, 0.1, 0)
	unstick_counts["hop"] += 1
	velocity = Vector3.ZERO
	progress_anchor = global_position
	repath_timer = 0.0


func _on_screen() -> bool:
	var cam: Camera3D = Game.player.camera
	return cam != null and cam.is_position_in_frustum(global_position + Vector3(0, 1.0, 0))


func _do_approach() -> void:
	var to: Vector3 = barrier.outside_point() - global_position
	to.y = 0.0
	if to.length() < 0.4:
		state = State.BREAKING
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var dir: Vector3 = to.normalized()
	var s := minf(speed, 3.0) * Game.water_speed(global_position)
	velocity.x = dir.x * s
	velocity.z = dir.z * s
	_face(dir)


func _do_breaking(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_face(-barrier.outward)
	# Swipe through the window if the player is standing right there.
	var p := Game.player.global_position
	if p.distance_to(global_position) < 2.0 and attack_timer <= 0.0:
		attack_timer = ATTACK_COOLDOWN
		Game.player.take_hit(attack_damage)
	if barrier.boards <= 0:
		_start_climb()
		return
	board_timer -= delta
	if board_timer <= 0.0:
		barrier.remove_board()
		board_timer = 1.4 if speed_type == "walk" else 1.0


func _start_climb() -> void:
	state = State.CLIMBING
	collision_mask = 0
	velocity = Vector3.ZERO
	var start := global_position
	var inside: Vector3 = barrier.inside_point()
	var crawling: bool = not barrier.crawl_exits.is_empty()
	if crawling:
		inside = barrier.landing  # drops onto the seats below the window
	var mid := (start + inside) * 0.5 + Vector3(0, 0.7, 0)
	mid.y = maxf(mid.y, start.y + 0.7)
	var t := create_tween()
	t.tween_property(self, "global_position", mid, 0.55)
	t.tween_property(self, "global_position", inside, 0.45)
	t.tween_callback(func():
		if state != State.CLIMBING:
			return
		if crawling:
			_start_crawl()
			return
		collision_mask = 1 | 8
		state = State.CHASE
		repath_timer = 0.0)


## Picks the stair aisle on the player's side (or either, if the player is straight ahead) and
## clambers along the seats toward it.
func _start_crawl() -> void:
	state = State.CRAWLING
	var exits: Array = barrier.crawl_exits
	var best: Vector3 = exits[randi() % exits.size()]
	var px: float = Game.player.global_position.x - global_position.x
	if absf(px) > 1.0:
		for e in exits:
			if signf(e.x - global_position.x) == signf(px):
				best = e
	crawl_exit = best
	# Along the seats to the end of the row, keeping to the seat cushions' height.
	crawl_to = Vector3(best.x - signf(best.x - global_position.x) * 0.6, global_position.y, global_position.z)


func _do_crawl(delta: float) -> void:
	var to := crawl_to - global_position
	_face(Vector3(to.x, 0.0, to.z) if Vector2(to.x, to.z).length() > 0.01 else crawl_exit - global_position)
	var step := float(_move.get("crawl_speed", 0.9)) * Game.water_speed(global_position) * delta
	if to.length() > step:
		global_position += to.normalized() * step
		velocity = to.normalized() * step / delta  # so the idle/walk check sees it moving
		return
	global_position = crawl_to
	if crawl_to.is_equal_approx(crawl_exit):
		collision_mask = 1 | 8
		velocity = Vector3.ZERO
		state = State.CHASE
		repath_timer = 0.0
		progress_anchor = global_position
		stuck_time = 0.0
		return
	# At the end of the seats: step down into the aisle.
	crawl_to = crawl_exit


func _do_chase(delta: float) -> void:
	var ppos := Game.player.global_position
	var to_player := ppos - global_position
	to_player.y = 0.0
	attacking = to_player.length() < attack_range
	if attacking:
		velocity.x = 0.0
		velocity.z = 0.0
		_face(to_player)
		if attack_timer <= 0.0:
			attack_timer = ATTACK_COOLDOWN
			Game.player.take_hit(attack_damage)
		return

	repath_timer -= delta
	if repath_timer <= 0.0:
		agent.target_position = ppos
		repath_timer = 0.25

	var next := agent.get_next_path_position()
	var dir := next - global_position
	dir.y = 0.0
	if dir.length() < 0.05:
		dir = to_player
	dir = dir.normalized()
	var s := speed * Game.water_speed(global_position)  # flood water slows zombies too
	agent.velocity = dir * s
	var v := safe_velocity if safe_velocity.length() > 0.01 else dir * s
	velocity.x = v.x
	velocity.z = v.z
	_face(dir)


func _face(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 0.25)


func take_damage(amount: float, headshot: bool, melee: bool) -> void:
	if state == State.DEAD:
		return
	if Game.is_instakill() and not instakill_immune:
		amount = health
	health -= int(amount)
	_set_flash(true)
	flash_timer = 0.08
	# +10 for every bullet or knife hit, the killing one included; the kill bonus comes after it.
	Game.add_points(10)
	if health <= 0:
		die(headshot, melee, true)


func die(headshot: bool, melee: bool, award: bool) -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	remove_from_group("zombies")
	collision_layer = 0
	collision_mask = 1
	Game.audio.play_at("zombie_death", global_position)
	Game.on_zombie_killed(self, headshot, melee, award)
	_set_flash(false)
	if headshot:
		if head_mesh:
			head_mesh.visible = false
		head_popped = true
	var t := create_tween()
	if anim == null:
		t.tween_property(self, "rotation:x", deg_to_rad(80), 0.35).set_ease(Tween.EASE_IN)
	else:
		t.tween_interval(0.35)  # the Death animation plays from _process
	t.tween_interval(2.5)
	t.tween_property(self, "position:y", position.y - 1.0, 1.2)
	t.tween_callback(queue_free)
