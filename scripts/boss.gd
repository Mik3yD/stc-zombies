extends "res://scripts/zombie.gd"
## Boss: a large zombie that fights alone in a boss round.
## Implements: production/epics/stc-zombies/story-002-boss-rounds.md (brief: Goal & fail state)
##
## All numbers come from data/boss_rounds.json:
##   interval                   a boss round replaces every Nth round
##   main_boss.health           full health of the recurring main boss
##   main_boss.damage           damage of one of its hits
##   main_boss.size             body scale (1.0 = normal zombie)
##   main_boss.speed_type       "walk", "run" or "sprint" (zombie speed table)
##   main_boss.retreat_seconds  how long a boss round lasts: the boss then leaves, and comes back next
##                              boss round with the health it has left (main and later bosses alike)
##   later_boss_growth          per-boss multiplier on health, damage and size, applied once for
##                              each boss after the main boss is dead (1st later boss = main * g^1)
##   max_size                   no boss grows past this size, so it fits under doors and hallway ceilings

const CONFIG_PATH := "res://data/boss_rounds.json"

var boss_name := "BOSS"
var max_health := 1
## The boss retreats when retreat_left runs out (tests can turn this off).
var retreats := false
var retreat_left := 0.0
var body_size := 1.0
## Where the boss's retreat drop (boss_rounds.json "retreat_drop") goes: set as it retreats.
var retreat_point := Vector3.ZERO


## Loads data/boss_rounds.json; returns {} (and warns) if it is missing or invalid.
static func load_config() -> Dictionary:
	if not FileAccess.file_exists(CONFIG_PATH):
		push_warning("Boss: %s is missing, there will be no boss rounds" % CONFIG_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if not parsed is Dictionary:
		push_warning("Boss: %s is not valid JSON, there will be no boss rounds" % CONFIG_PATH)
		return {}
	var problem := _config_problem(parsed)
	if problem != "":
		push_warning("Boss: %s %s, there will be no boss rounds" % [CONFIG_PATH, problem])
		return {}
	return parsed


## Why cfg can't be used, or "" if it can. Checked once at load so a bad value can't crash a round
## (e.g. interval 0 would divide by zero in Game.is_boss_round).
static func _config_problem(cfg: Dictionary) -> String:
	if not (cfg.get("interval") is float or cfg.get("interval") is int) or int(cfg["interval"]) < 1:
		return "needs \"interval\" as a whole number of 1 or more"
	for section in ["main_boss", "later_boss_growth"]:
		if not cfg.get(section) is Dictionary:
			return "is missing \"%s\"" % section
	for key in ["health", "damage", "size", "retreat_seconds"]:
		var v: Variant = cfg["main_boss"].get(key)
		if not (v is float or v is int) or float(v) <= 0.0:
			return "needs main_boss.%s above 0" % key
	if not cfg["main_boss"].get("speed_type") in ["walk", "run", "sprint"]:
		return "needs main_boss.speed_type of walk, run or sprint"
	for key in ["health", "damage", "size"]:
		var g: Variant = cfg["later_boss_growth"].get(key)
		if not (g is float or g is int) or float(g) <= 0.0:
			return "needs later_boss_growth.%s above 0" % key
	return ""


## Stats for the boss of a boss round. later_index is 0 for the main boss, n for the nth boss
## fought after it. Returns {health, damage, size, speed_type, retreat_seconds}.
static func stats_for(cfg: Dictionary, later_index: int) -> Dictionary:
	var main: Dictionary = cfg["main_boss"]
	var growth: Dictionary = cfg["later_boss_growth"]
	return {
		"health": int(float(main["health"]) * pow(float(growth["health"]), later_index)),
		"damage": int(float(main["damage"]) * pow(float(growth["damage"]), later_index)),
		"size": minf(float(main["size"]) * pow(float(growth["size"]), later_index), float(cfg.get("max_size", INF))),
		"speed_type": main["speed_type"],
		"retreat_seconds": float(main["retreat_seconds"]),
	}


## Call before add_child. stats come from stats_for; name is shown on the HUD.
func configure(stats: Dictionary, display_name: String, can_retreat: bool) -> void:
	boss_name = display_name
	max_health = int(stats["health"])
	attack_damage = int(stats["damage"])
	body_size = float(stats["size"])
	retreats = can_retreat
	retreat_left = float(stats["retreat_seconds"])
	instakill_immune = true


func _ready() -> void:
	super()
	attack_range *= body_size
	head_height *= body_size  # the head mesh is scaled and raised by body_size below
	neck_rest_height *= body_size
	for c in get_children():
		if c is MeshInstance3D or c == model:
			c.scale *= body_size
			c.position *= body_size
		elif c is CollisionShape3D:
			var shape := (c as CollisionShape3D).shape as CapsuleShape3D
			shape.radius *= body_size
			shape.height *= body_size
			c.position.y *= body_size
	if agent:
		agent.radius *= body_size
		agent.height *= body_size
	Game.on_boss_hurt(self)


## The boss is its own variant: data/zombie_variants.json "boss" (its look, its heavy walk, its
## armour and glowing eyes).
func _pick_variant() -> Dictionary:
	return Variants.pick(true)


## The boss always uses data/zombie_models.json's "boss_model".
func _pick_model() -> Dictionary:
	var cfg := _load_models()
	for m in cfg.get("models", []):
		if m.get("name") == cfg.get("boss_model"):
			return m
	return super()


func _process(delta: float) -> void:
	super(delta)  # flash and animation
	if not retreats or state == State.DEAD or get_tree().paused or Game.zombies_frozen or puppet:
		return
	retreat_left -= delta
	if retreat_left <= 0.0:
		retreat_point = _drop_point()
		state = State.DEAD
		remove_from_group("zombies")
		Game.on_boss_retreated(self)
		queue_free()


## Where the player can reach: where the boss stands once it is in, otherwise just inside the
## window it was coming through (for the projection booth, the top of the stair aisle nearer the
## player, where it would have climbed down).
func _drop_point() -> Vector3:
	if state == State.CHASE:
		return global_position
	if not barrier.row_exits.is_empty():
		var best: Vector3 = barrier.row_exits[0]
		for e in barrier.row_exits:
			if Game.nearest_player_distance(e) < Game.nearest_player_distance(best):
				best = e
		return best
	return barrier.inside_point()


func take_damage(amount: float, headshot: bool, melee: bool, by: Node3D = null) -> void:
	super(amount, headshot, melee, by)
	if state != State.DEAD:
		Game.on_boss_hurt(self)


## A Nuke (award == false) does not kill a boss; only damage does.
func die(headshot: bool, melee: bool, award: bool, by: Node3D = null) -> void:
	if not award or state == State.DEAD:
		return
	super(headshot, melee, award, by)
	Game.on_boss_killed(self)
