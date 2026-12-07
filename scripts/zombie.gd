extends CharacterBody3D
## Zombie: spawns outside a boarded window, tears the boards off, climbs in, then hunts the player.

## ROW_WALK: through a window that opens over the top row (the projection booth), where the seats
## have been ripped out: it drops onto the floor and walks along the row to a stair aisle.
enum State { APPROACH, BREAKING, CLIMBING, CHASE, DEAD, ROW_WALK }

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
const Variants := preload("res://scripts/zombie_variants.gd")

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

var state: State = State.APPROACH
var barrier: Node3D
var health := 150
var speed := 1.2
var speed_type := "walk"
var agent: NavigationAgent3D
var attack_timer := 0.0
var board_timer := 1.0
var repath_timer := 0.0
## While ROW_WALK: the end of the cleared row it is walking along, then where it steps into the aisle.
var row_to := Vector3.ZERO
var row_exit := Vector3.ZERO
var safe_velocity := Vector3.ZERO
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var skin_mat: StandardMaterial3D
var skin_color: Color
var head_mesh: MeshInstance3D
var flash_timer := 0.0
var groan_timer := 0.0
## Per-instance combat values; a boss overrides them (data/boss_rounds.json).
var attack_damage: int = Game.difficulty_value("zombie_damage")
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
var _was_attacking := false  ## for the attack snarl (audio), as attacking switches on
## The player it is going for this frame: the nearest one standing (Game.nearest_player).
var target: Node3D = null
## On a joiner's device: shows the host's zombie (Net), which does the thinking. Set before adding.
var puppet := false
## The host's number for it (0: not in a co-op game).
var net_id := 0
## Where the host last had it (a puppet glides there), its heading and pace.
var net_target := Vector3.ZERO
var net_yaw := 0.0
var _net_speed := 0.0
## The model and size it was built with (joiners build the same).
var model_entry: Dictionary = {}
var model_size := 1.0
## Getting unstuck: where it last made progress, how long since, and a sidestep in progress.
var progress_anchor := Vector3.ZERO
var stuck_time := 0.0
var sidestep_left := 0.0
var sidestep_dir := Vector3.ZERO
## True once it has become the round's last zombie and sped up.
var is_last := false
## Health it spawned with, and the damage its legs have taken (see leg_hit).
var spawn_health := 150
var leg_damage := 0.0
## True once its legs are shot out: it crawls along the ground (data/zombie_movement.json "crawler").
var legless := false
## Holds the model while legless, pitched forward so it lies on the ground.
var crawl_pivot: Node3D = null
var body_shape: CollisionShape3D = null
## Crawling, bullets hit this instead of the small body it moves with: a capsule lying along it,
## on its own physics layer (HITBOX_LAYER) so nothing walks into it. Its meta "hit_owner" is us.
var crawl_hitbox: StaticBody3D = null
## How this zombie looks and moves (data/zombie_variants.json), picked in _build_body.
var variant: Dictionary = {}
## Animation and movement speed from the variant (1 = normal).
var tempo := 1.0
## The variant's posture, laid over every animation frame (Variants.make_posture).
var posture: Dictionary = {}
var posture_time := 0.0
## How high its neck (the head bone's joint) is above its feet standing straight: set when it is
## built, before any posture. current_head_height measures from it.
var neck_rest_height := 0.0
const HITBOX_LAYER := 128


func setup(b: Node3D, hp: int, spd: String) -> void:
	barrier = b
	health = hp
	spawn_health = hp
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
	body_shape = col
	_build_body()
	if puppet:
		return  # the host's zombie finds the way; this one only shows it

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

	global_position = barrier.spawn_point()
	_face(barrier.outside_point() - global_position)
	board_timer = randf_range(0.6, 1.2)
	progress_anchor = global_position


## Uses a model from data/zombie_models.json; falls back to simple shapes if none loads.
func _build_body() -> void:
	variant = _pick_variant()
	tempo = float(variant.get("tempo", 1.0))
	speed *= tempo
	var entry: Dictionary = get_meta("force_model") if has_meta("force_model") else _pick_model()
	model_entry = entry
	if entry.is_empty() or not _build_model(entry):
		_build_shapes()
	var h: Array = variant.get("height", [1.0, 1.0])
	var size: float = get_meta("force_size") if has_meta("force_size") else randf_range(float(h[0]), float(h[1]))
	model_size = size
	if model:
		model.scale *= size
	head_height *= size
	if skeleton and head_bone >= 0:
		if anim:
			anim.advance(0.0)  # pose it (no posture yet) before measuring
		neck_rest_height = head_position().y - global_position.y


## A random variant; a boss overrides this.
func _pick_variant() -> Dictionary:
	if has_meta("force_variant"):
		return get_meta("force_variant")  # tests and screenshots
	return Variants.pick(false)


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
		var skin := Variants.material(String(skins[randi() % skins.size()]), variant)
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
		_add_crawler_clip()
		_play("idle")
	if skeleton:
		posture = Variants.make_posture(self, skeleton, variant)
		if variant.get("armor", false):
			Variants.add_armor(self, skeleton, variant)
	return true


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
	# A snarl as it starts swiping (puppets too: the host sends attacking).
	if attacking and not _was_attacking and state != State.DEAD:
		Game.audio.zombie_attack(self)
	_was_attacking = attacking
	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0:
			_set_flash(false)
	if anim == null:
		return
	if Game.zombies_frozen and state != State.DEAD:
		return  # held mid-pose
	if legless:
		if state != State.DEAD:
			_play("crawler")
		elif anim.is_playing():
			anim.pause()  # lies still where it died
	else:
		_process_anim()
	anim.advance(delta * tempo)
	posture_time += delta * tempo
	if not posture.is_empty() and not legless:
		Variants.apply_posture(skeleton, posture, posture_time, Vector2(velocity.x, velocity.z).length())
	if head_popped and head_bone >= 0:
		skeleton.set_bone_pose_scale(head_bone, Vector3.ONE * 0.001)


func _process_anim() -> void:
	match state:
		State.DEAD:
			_play("death")
		State.CLIMBING:
			_play("climb")
		State.BREAKING:
			_play("break" if anim_names.has("break") else "attack")
		_:
			if attacking:
				_play("attack")
			elif Vector2(velocity.x, velocity.z).length() < 0.1:
				_play("idle")
			else:
				_play(speed_type if anim_names.has(speed_type) else ("walk" if speed_type == "walk" else "run"))


## The original look, used when no model loads.
func _build_shapes() -> void:
	skin_color = Color(0.35, 0.45, 0.3).lerp(Color(0.45, 0.42, 0.35), randf()) * Variants.tint(variant)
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
	if puppet:
		_puppet_step(delta)
		return
	if state == State.DEAD or state == State.CLIMBING:
		return
	# It goes for the nearest player still standing; with nobody standing it waits.
	target = Game.nearest_player(global_position)
	if target == null:
		velocity.x = 0.0
		velocity.z = 0.0
		attacking = false
		return
	if Game.zombies_frozen:  # debug cheat (F6): stand still, no attacks
		velocity = Vector3.ZERO
		return
	if state == State.ROW_WALK:
		_do_row_walk(delta)
		return

	if global_position.y < -20.0:  # fell out of the map (the lower level's floor is at y -10.5)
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


## The round's last zombie (once no more are left to spawn) speeds up to last_zombie_speed
## (data/zombie_movement.json; "" leaves it at its own pace).
func _check_last_zombie() -> void:
	if is_last or legless or "boss_name" in self or Game.to_spawn > 0 or Game.zombies_alive != 1:
		return
	is_last = true
	var fast: String = _move.get("last_zombie_speed", "")
	if not SPEEDS.has(fast):
		return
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
	var player_d := Game.nearest_player_distance(global_position)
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
	# Only this device's camera can be checked; other players count by distance (respawn_min_distance).
	if Game.player == null or Game.player.camera == null:
		return false
	return Game.player.camera.is_position_in_frustum(global_position + Vector3(0, 1.0, 0))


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
	var p := target.global_position
	if p.distance_to(global_position) < 2.0 and attack_timer <= 0.0:
		attack_timer = ATTACK_COOLDOWN
		target.take_hit(attack_damage)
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
	var onto_row: bool = not barrier.row_exits.is_empty()
	if onto_row:
		inside = barrier.landing  # drops onto the cleared row below the window
	var t := create_tween()
	if barrier.open:
		# No window to climb: it walks on down the landing's steps.
		_face(inside - start)
		t.tween_property(self, "global_position", inside, start.distance_to(inside) / maxf(minf(speed, 3.0), 1.0))
	else:
		var mid := (start + inside) * 0.5 + Vector3(0, 0.7, 0)
		mid.y = maxf(mid.y, start.y + 0.7)
		t.tween_property(self, "global_position", mid, 0.55)
		t.tween_property(self, "global_position", inside, 0.45)
	t.tween_callback(func():
		if state != State.CLIMBING:
			return
		if onto_row:
			_start_row_walk()
			return
		collision_mask = 1 | 8
		state = State.CHASE
		repath_timer = 0.0)


## Picks the stair aisle on the player's side (or either, if the player is straight ahead) and
## walks along the cleared row toward it, at its own speed.
func _start_row_walk() -> void:
	state = State.ROW_WALK
	var exits: Array = barrier.row_exits
	var best: Vector3 = exits[randi() % exits.size()]
	var px: float = (target.global_position.x if target else global_position.x) - global_position.x
	if absf(px) > 1.0:
		for e in exits:
			if signf(e.x - global_position.x) == signf(px):
				best = e
	row_exit = best
	# Along the row to its end, then into the aisle.
	row_to = Vector3(best.x - signf(best.x - global_position.x) * 0.6, global_position.y, global_position.z)


func _do_row_walk(delta: float) -> void:
	attack_timer -= delta
	var step := speed * Game.water_speed(global_position) * delta
	# The row is too narrow for the navmesh, so it walks straight along it. If the player is up on
	# the row too, it goes along the row to them and attacks there.
	var pp := target.global_position
	var end_x := absf(row_exit.x)
	if absf(pp.y - global_position.y) < 0.8 and absf(pp.z - global_position.z) < 1.0 and absf(pp.x) < end_x:
		var along := Vector3(pp.x - global_position.x, 0.0, 0.0)
		_face(pp - global_position)
		attacking = Vector2(pp.x - global_position.x, pp.z - global_position.z).length() < attack_range
		if attacking:
			velocity = Vector3.ZERO
			if attack_timer <= 0.0:
				attack_timer = ATTACK_COOLDOWN
				target.take_hit(attack_damage)
			return
		global_position += along.normalized() * minf(step, along.length())
		velocity = along.normalized() * speed
		# Afterwards, carry on to the aisle on that side.
		row_exit = row_exit if signf(row_exit.x) == signf(along.x) else Vector3(-row_exit.x, row_exit.y, row_exit.z)
		row_to = Vector3(row_exit.x - signf(row_exit.x) * 0.6, global_position.y, global_position.z)
		return
	attacking = false
	var to := row_to - global_position
	_face(Vector3(to.x, 0.0, to.z) if Vector2(to.x, to.z).length() > 0.01 else row_exit - global_position)
	if to.length() > step:
		global_position += to.normalized() * step
		velocity = to.normalized() * step / delta  # so the idle/walk check sees it moving
		return
	global_position = row_to
	if row_to.is_equal_approx(row_exit):
		collision_mask = 1 | 8
		velocity = Vector3.ZERO
		state = State.CHASE
		repath_timer = 0.0
		progress_anchor = global_position
		stuck_time = 0.0
		return
	# At the end of the row: step into the aisle.
	row_to = row_exit


func _do_chase(delta: float) -> void:
	var ppos := target.global_position
	var to_player := ppos - global_position
	to_player.y = 0.0
	attacking = to_player.length() < attack_range
	if attacking:
		velocity.x = 0.0
		velocity.z = 0.0
		_face(to_player)
		if attack_timer <= 0.0:
			attack_timer = ATTACK_COOLDOWN
			target.take_hit(attack_damage)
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


## by: the player who hit it, who gets the points (null: the local player).
func take_damage(amount: float, headshot: bool, melee: bool, by: Node3D = null) -> void:
	if state == State.DEAD:
		return
	if puppet:
		# The host deals it (and pays the shooter); flash now so the hit shows at once.
		Game.net.request_hit(self, amount, headshot, melee, 0.0)
		_set_flash(true)
		flash_timer = 0.08
		return
	if Game.is_instakill() and not instakill_immune:
		amount = health
	health -= int(amount)
	_set_flash(true)
	flash_timer = 0.08
	# +10 for every bullet or knife hit, the killing one included; the kill bonus comes after it.
	Game.add_points(10, by)
	if health <= 0:
		die(headshot, melee, true, by)


## Where a bullet hitting at pos struck: "head", "legs" or "body". Standing, by height above the
## feet (head_height, and data/zombie_movement.json "crawler" "leg_height"); crawling, the head is
## whatever is near the head bone and the rest is body.
func hit_region(pos: Vector3) -> String:
	if legless:
		var r := float(_move.get("crawler", {}).get("head_radius", 0.3))
		return "head" if pos.distance_to(head_position()) < r else "body"
	var up := pos.y - global_position.y
	if up > current_head_height():
		return "head"
	if up < float(_move.get("crawler", {}).get("leg_height", 0.8)) and not "boss_name" in self:
		return "legs"
	return "body"


## Where its head starts, in metres above its feet, as it stands right now: head_height moved up
## or down with its neck, so a hunched or drooping zombie's lowered head still takes headshots.
func current_head_height() -> float:
	if skeleton == null or head_bone < 0:
		return head_height
	return head_height + (head_position().y - global_position.y) - neck_rest_height


## The middle of its head, in the world.
func head_position() -> Vector3:
	if skeleton and head_bone >= 0:
		return skeleton.global_transform * skeleton.get_bone_global_pose(head_bone).origin
	if head_mesh:
		return head_mesh.global_position
	return global_position + Vector3(0, head_height + 0.15, 0)


## A hit to the legs that it survived (after take_damage). Once its legs have taken
## data/zombie_movement.json "crawler" "leg_damage_fraction" of the health it spawned with, it
## drops to the ground and crawls. Bosses never do.
func leg_hit(amount: float) -> void:
	if state == State.DEAD or legless or "boss_name" in self:
		return
	if puppet:
		Game.net.request_hit(self, 0.0, false, false, amount)
		return
	leg_damage += amount
	if leg_damage >= spawn_health * float(_move.get("crawler", {}).get("leg_damage_fraction", 0.6)):
		become_crawler()


## Drops to the ground: the model lies face down and the arms drag it along (the "crawler" clip),
## its body shrinks to a low ball at the shoulders, and it crawls at "crawler" "speed".
func become_crawler() -> void:
	if legless:
		return
	legless = true
	Game.net.zombie_crawls(self)
	var cfg: Dictionary = _move.get("crawler", {})
	speed = float(cfg.get("speed", 0.8))
	if agent:
		agent.max_speed = speed
		agent.height = 0.7
	if body_shape:
		var cap := body_shape.shape as CapsuleShape3D
		cap.radius = 0.35
		cap.height = 0.7
		body_shape.position.y = 0.35
	crawl_pivot = Node3D.new()
	crawl_pivot.name = "CrawlPivot"
	add_child(crawl_pivot)
	for c in get_children():
		if c != crawl_pivot and (c == model or (model == null and c is MeshInstance3D)):
			c.reparent(crawl_pivot, false)
	crawl_pivot.rotation.x = -deg_to_rad(float(cfg.get("pitch_degrees", 80.0)))
	var off: Array = cfg.get("model_offset", [0.0, 0.15, 1.1])
	crawl_pivot.position = Vector3(float(off[0]), float(off[1]), float(off[2]))
	current_anim = ""
	# The body lies from the feet (at the pivot) forward to the head, about 1.8 m.
	var pitch := deg_to_rad(float(cfg.get("pitch_degrees", 80.0)))
	var head_z := float(off[2]) - 1.8 * sin(pitch)
	var lying := CapsuleShape3D.new()
	lying.radius = 0.3
	lying.height = absf(float(off[2]) - head_z) + 0.3
	var hs := CollisionShape3D.new()
	hs.shape = lying
	hs.rotation.x = PI / 2
	crawl_hitbox = StaticBody3D.new()
	crawl_hitbox.name = "CrawlHitbox"
	crawl_hitbox.collision_layer = HITBOX_LAYER
	crawl_hitbox.collision_mask = 0
	crawl_hitbox.set_meta("hit_owner", self)
	crawl_hitbox.position = Vector3(0, 0.3, (float(off[2]) + head_z) * 0.5)
	crawl_hitbox.add_child(hs)
	add_child(crawl_hitbox)


## Adds the "crawler" clip to the model (once: every zombie shares the model's animations). It is
## built from the skeleton's rest pose, for a body pitched face down by become_crawler: the arms
## reach out ahead and pull back in turns, the head is raised to look ahead, the spine twists a
## little with each pull, and the legs trail straight. Directions are worked out in the zombie's
## own space (forward -Z, up +Y) and turned into the skeleton's, whatever way the model is rigged.
func _add_crawler_clip() -> void:
	if skeleton == null:
		return
	var lib := anim.get_animation_library("")
	if lib == null:
		return
	if not lib.has_animation("crawler"):
		lib.add_animation("crawler", _make_crawler_clip())
	anim_names["crawler"] = "crawler"


func _make_crawler_clip() -> Animation:
	var cfg: Dictionary = _move.get("crawler", {})
	var cycle := float(cfg.get("stroke_seconds", 1.3))
	var keys := 12
	# Zombie space to skeleton space (directions only).
	var to_skel := (global_transform.affine_inverse() * skeleton.global_transform).basis.orthonormalized().inverse()
	var up := (to_skel * Vector3.UP).normalized()
	var fwd := (to_skel * Vector3.FORWARD).normalized()
	var side_axis := (to_skel * Vector3.RIGHT).normalized()
	var n := skeleton.get_bone_count()
	var clip := Animation.new()
	clip.length = cycle
	clip.loop_mode = Animation.LOOP_LINEAR
	var root_node: Node = anim.get_node(anim.root_node)
	var skel_path := String(root_node.get_path_to(skeleton))
	var rot_tracks := {}
	for i in n:
		var tp := clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(tp, NodePath("%s:%s" % [skel_path, skeleton.get_bone_name(i)]))
		clip.position_track_insert_key(tp, 0.0, skeleton.get_bone_rest(i).origin)
		var tr := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(tr, NodePath("%s:%s" % [skel_path, skeleton.get_bone_name(i)]))
		rot_tracks[i] = tr
	var arms := []  # [upper arm, lower arm, hand, phase]
	for pair in [["u_arm_L", "l_arm_L", "hand_L", 0.0], ["u_arm_R", "l_arm_R", "hand_R", 0.5]]:
		var u := skeleton.find_bone(pair[0])
		var l := skeleton.find_bone(pair[1])
		var h := skeleton.find_bone(pair[2])
		if u >= 0 and l >= 0 and h >= 0:
			arms.append([u, l, h, pair[3]])
	var head := skeleton.find_bone(String(_load_models()["models"][0].get("head_bone", "head")))
	var spine := skeleton.find_bone("spine2")
	var reach := deg_to_rad(float(cfg.get("reach_degrees", 15.0)))
	var pull := deg_to_rad(float(cfg.get("pull_degrees", 95.0)))
	for k in keys + 1:
		var time := cycle * k / keys
		var posed := {}
		var overrides := {}
		var twist := 0.0
		for a in arms:
			# 0..1 through this arm's stroke: reach out (quick), then pull back (slow).
			var ph := fmod(float(k) / keys + a[3], 1.0)
			var ang := lerpf(pull, reach, ph / 0.35) if ph < 0.35 else lerpf(reach, pull, (ph - 0.35) / 0.65)
			var out_x := signf((skeleton.get_bone_global_rest(a[2]).origin - skeleton.get_bone_global_rest(a[0]).origin).dot(side_axis))
			# Standing up is "ahead" once face down; forward is "down into the floor".
			var dir_u := (up * cos(ang) + fwd * sin(ang) + side_axis * out_x * 0.3).normalized()
			var dir_l := (up * cos(ang + 0.35) + fwd * sin(ang + 0.35) + side_axis * out_x * 0.15).normalized()
			overrides[a[0]] = dir_u
			overrides[a[1]] = dir_l
			twist += (0.5 - absf(ph - 0.5)) * (1.0 if a[3] == 0.0 else -1.0)
		for i in n:
			var parent := skeleton.get_bone_parent(i)
			var chained: Basis = skeleton.get_bone_rest(i).basis
			if parent >= 0:
				chained = (posed[parent] as Basis) * chained
			if overrides.has(i):
				# Turn the bone about its joint so it points at the wanted direction.
				var child := -1
				for c in skeleton.get_bone_children(i):
					child = c
				var cur := (chained * skeleton.get_bone_rest(child).origin).normalized()
				chained = Basis(Quaternion(cur, overrides[i])) * chained
			elif i == head:
				chained = Basis(side_axis, deg_to_rad(float(cfg.get("head_up_degrees", 60.0)))) * chained
			elif i == spine:
				chained = Basis(up, twist * 0.35) * Basis(side_axis, deg_to_rad(10.0)) * chained
			posed[i] = chained
			var local: Basis = chained if parent < 0 else (posed[parent] as Basis).inverse() * chained
			clip.rotation_track_insert_key(rot_tracks[i], time, local.get_rotation_quaternion())
	return clip


func die(headshot: bool, melee: bool, award: bool, by: Node3D = null) -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	remove_from_group("zombies")
	collision_layer = 0
	collision_mask = 1
	if crawl_hitbox:
		crawl_hitbox.collision_layer = 0
	Game.on_zombie_killed(self, headshot, melee, award, by)
	Game.net.zombie_died(self, headshot)
	_die_look(headshot)


## The host says this puppet died: it falls as the host's did.
func net_die(headshot: bool) -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	remove_from_group("zombies")
	collision_layer = 0
	if crawl_hitbox:
		crawl_hitbox.collision_layer = 0
	_die_look(headshot)


## The host's latest pose for this puppet.
func net_pose(pos: Vector3, yaw: float, st: int, is_attacking: bool, pace: float) -> void:
	if state == State.DEAD:
		return
	net_target = pos
	net_yaw = yaw
	state = st as State
	attacking = is_attacking
	_net_speed = pace


## A puppet glides to the host's position for it, facing the host's way.
func _puppet_step(delta: float) -> void:
	if state == State.DEAD:
		return
	var k := clampf(12.0 * delta, 0.0, 1.0)
	var to := net_target - global_position
	if to.length() > 3.0:
		global_position = net_target
	else:
		global_position += to * k
	rotation.y = lerp_angle(rotation.y, net_yaw, k)
	# Its walk cycle follows the host's pace (the animation reads velocity).
	var flat := Vector3(to.x, 0.0, to.z)
	velocity = flat.normalized() * _net_speed if flat.length() > 0.02 else Vector3.ZERO


## The death sound, the head popping and the fall, then gone.
func _die_look(headshot: bool) -> void:
	Game.audio.play_at("zombie_death", global_position)
	_set_flash(false)
	if headshot:
		Game.audio.play_at("headshot", global_position)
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
