extends Node
## Global game state (autoload "Game"): points, rounds, spawning, power-ups, zones.

## The local player's points changed (other players' points: player_points_changed).
signal points_changed(points: int, delta: int)
## Any player's points changed (the HUD's team list).
signal player_points_changed(who: Node3D, points: int)
## A player joined or left, or went down, was revived or bled out (the HUD's team list).
signal players_changed
signal round_changed(round_number: int)
signal round_ended(round_number: int)
signal message(text: String)
signal power_turned_on
signal game_over(round_number: int)
## A boss spawned or was hurt. The HUD shows its health bar.
signal boss_health_changed(boss_name: String, health: int, max_health: int)
## The boss left the fight (killed or retreated); hide its health bar.
signal boss_left
## The main boss was killed for good: the main-quest end. The run continues.
signal main_quest_won

const ZombieScript := preload("res://scripts/zombie.gd")
const PowerupScript := preload("res://scripts/powerup.gd")
const AudioScript := preload("res://scripts/audio.gd")
const BossScript := preload("res://scripts/boss.gd")
const LevelBuilder := preload("res://scripts/level_builder.gd")
const KillCounterScript := preload("res://scripts/kill_counter.gd")
const NetScript := preload("res://scripts/net.gd")
const CommsScript := preload("res://scripts/comms.gd")
const MAIN_SCENE := "res://scenes/main.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
## Flooded lower level tuning (story 003). Keys:
##   water_speed                 move-speed multiplier for anyone standing in the flood water
##   horde_every                 a round n (n % horde_every == 0) that starts with the player in the
##                               lower level is a horde round (boss rounds stay boss rounds)
##   horde_size_mult             a horde round adds round_count * this many extra zombies
##   horde_spawn_interval_mult   spawn interval multiplier during a horde round (0.5 = twice as fast)
##   horde_max_alive             cap on zombies alive at once during a horde round (normally MAX_ALIVE)
const LOWER_LEVEL_CONFIG := "res://data/lower_level.json"
const LOWER_LEVEL_DEFAULTS := {"water_speed": 1.0, "horde_every": 0, "horde_size_mult": 0.0,
	"horde_spawn_interval_mult": 1.0, "horde_max_alive": 24}

## Co-op tuning: data/coop_tuning.json, merged over COOP_DEFAULTS (see its "_doc").
const COOP_CONFIG := "res://data/coop_tuning.json"
const COOP_DEFAULTS := {"max_players": 4, "zombie_count_mult": [1.0, 1.5, 2.0, 2.5], "bleed_out_seconds": 30.0,
	"revive_seconds": 4.0, "revive_health": 1.0, "respawn_points_floor": 500,
	"colors": ["#4da6ff", "#ff5a5a", "#5aff7a", "#ffd24d"],
	"relay_url": "wss://stc-zombies-relay.fly.dev"}
## How hard the rounds are (zombie damage, health, numbers, spawn pace and speed); see the file.
const DIFFICULTY_CONFIG := "res://data/difficulty_tuning.json"
const DIFFICULTY_DEFAULTS := {"zombie_damage": 50, "zombie_health_mult": 1.0, "zombie_count_mult": 1.0,
	"spawn_interval_mult": 1.0, "spawn_interval_min": 0.4, "regen_delay_seconds": 3.0,
	"speed_by_round": [{"to_round": 2, "run": 0.0, "sprint": 0.0}, {"to_round": 3, "run": 0.2, "sprint": 0.0},
		{"to_round": 6, "run": 0.55, "sprint": 0.0}, {"to_round": 9, "run": 0.85, "sprint": 0.0},
		{"to_round": 9999, "run": 1.0, "sprint": 0.35}]}
const START_POINTS := 500

const MAX_ALIVE := 24
const INTERMISSION := 10.0
const POWERUP_KINDS := ["max_ammo", "insta_kill", "double_points", "nuke", "carpenter"]

var current_round := 0
## The player on this device (camera, HUD, controls). Other players are in players too.
var player: Node3D = null
## Every player in the game, this device's included, in the order they joined.
var players: Array = []
## data/coop_tuning.json merged over COOP_DEFAULTS.
var coop: Dictionary = {}
## data/difficulty_tuning.json merged over DIFFICULTY_DEFAULTS.
var difficulty: Dictionary = {}
## The local player's points. Each player keeps their own (player.points); this reads and sets the
## local one's, as the single-player game always did.
var points: int:
	get:
		return player.points if player else START_POINTS
	set(v):
		if player:
			player.points = v
var hud: Node = null
var world: Node3D = null
## Sound and music player, created in _ready.
var audio: AudioScript = null
var nav_region: NavigationRegion3D = null
var barriers: Array = []
var open_zones := {}
var power_on := false
var zombies_alive := 0
var to_spawn := 0
var spawn_timer := 0.0
var intermission := 0.0
var running := false
var is_game_over := false
var instakill_time := 0.0
var double_points_time := 0.0
var drops_this_round := 0
var kills := 0
var headshots := 0
## data/boss_rounds.json (empty if it failed to load: then there are no boss rounds).
var boss_config: Dictionary = {}
## Health the current boss has left after retreating; it comes back with it next boss round.
## -1 means the next boss starts at full health. Lasts for this run only.
var boss_health := -1
var main_boss_dead := false
## Later bosses killed (this run). The next later boss is one size up from the last one killed.
var later_bosses := 0
var boss_stats: Dictionary = {}
## The boss of the current boss round, once it has spawned.
var current_boss: Node3D = null
## data/lower_level.json merged over LOWER_LEVEL_DEFAULTS (defaults mean: no slowdown, no hordes).
var lower_config: Dictionary = {}
## True while the current round is a lower-level horde round.
var horde_active := false
## Community kill counter (story 004); a child of this autoload, so it survives restarts.
var kill_counter: KillCounterScript = null
## Wi-Fi co-op (net.gd); a child of this autoload. Offline unless a game was hosted or joined.
var net: NetScript = null
## Gamer tag, text chat and voice chat (comms.gd); a child of this autoload.
var comms: CommsScript = null
## A debug cheat was used this run: the run's kills are not reported to the community counter.
var cheats_used := false
## Debug cheat (F6): every zombie stands still and harmless, none spawn and the round waits.
var zombies_frozen := false
## Phone or tablet (or a PC started with `-- --touch`): on-screen controls instead of keyboard and mouse.
var touch_mode := false
## Graphics quality preset in use ("high", "medium", "low"; data/graphics_quality.json) and its settings.
var quality := "high"
var graphics: Dictionary = {}
## Show the frames-per-second readout on the HUD (menu toggle, saved).
var show_fps := false
var _graphics_config: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	touch_mode = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") \
		or "--touch" in OS.get_cmdline_user_args()
	if touch_mode and not OS.has_feature("mobile"):
		Input.emulate_touch_from_mouse = true  # try the touch controls on a PC with the mouse
	_load_graphics()
	boss_config = BossScript.load_config()
	lower_config = _load_lower_config()
	coop = _load_json_over(COOP_CONFIG, COOP_DEFAULTS)
	difficulty = _load_json_over(DIFFICULTY_CONFIG, DIFFICULTY_DEFAULTS)
	audio = AudioScript.new()
	add_child(audio)
	kill_counter = KillCounterScript.new()
	add_child(kill_counter)
	net = NetScript.new()
	net.name = "Net"
	add_child(net)
	comms = CommsScript.new()
	comms.name = "Comms"
	add_child(comms)
	kill_counter.unlock_reached.connect(func():
		if running:
			unlock_lower_level()
			message.emit("THE COMMUNITY HIT %d KILLS — THE LOWER LEVEL IS OPEN" % kill_counter.unlock_total()))
	round_changed.connect(func(_r: int): audio.play("round_start"))
	game_over.connect(func(_r: int):
		audio.stop_music()
		audio.play("game_over"))


func reset() -> void:
	current_round = 0
	player = null
	players.clear()
	hud = null
	world = null
	nav_region = null
	barriers.clear()
	open_zones = {"theatre": true}
	power_on = false
	zombies_alive = 0
	to_spawn = 0
	spawn_timer = 0.0
	intermission = 0.0
	running = false
	is_game_over = false
	instakill_time = 0.0
	double_points_time = 0.0
	drops_this_round = 0
	kills = 0
	headshots = 0
	boss_health = -1
	main_boss_dead = false
	later_bosses = 0
	boss_stats = {}
	horde_active = false
	cheats_used = false
	zombies_frozen = false


## True on the device that runs the game: alone, or the host. A joiner shows what the host sends.
func is_authority() -> bool:
	return net == null or not net.is_client()


func start_game() -> void:
	if net.is_host():
		net.hook_game_signals()
	running = true
	intermission = 3.0
	if is_authority():
		message.emit("Scarborough Town Centre")
	audio.start_music()
	if kill_counter.unlocked:
		unlock_lower_level()  # the community already unlocked it in an earlier run


# ---------------------------------------------------------------- players
## Adds a player to the game (players call this from _ready). The local one becomes Game.player.
func register_player(p: Node3D) -> void:
	if not players.has(p):
		players.append(p)
	if p.is_local and player == null:
		player = p
	players_changed.emit()


func unregister_player(p: Node3D) -> void:
	players.erase(p)
	if player == p:
		player = null
	players_changed.emit()
	if running and not players.is_empty() and standing_players().is_empty():
		trigger_game_over()


## Players up and fighting: not downed, not bled out.
func standing_players() -> Array:
	return players.filter(func(p: Node3D) -> bool: return is_instance_valid(p) and not p.downed and not p.dead)


## The standing player nearest pos (null if nobody is standing). Zombies chase this one.
func nearest_player(pos: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for p: Node3D in standing_players():
		var d := p.global_position.distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = p
	return best


## The distance from pos to the nearest player, standing or not (INF with no players).
func nearest_player_distance(pos: Vector3) -> float:
	var best := INF
	for p: Node3D in players:
		if is_instance_valid(p):
			best = minf(best, p.global_position.distance_to(pos))
	return best


## A player went down or bled out: the game ends once nobody is left standing.
func on_player_down(p: Node3D) -> void:
	players_changed.emit()
	if not is_authority():
		return  # the host decides, from this player's state
	if p.dead:
		message.emit("%s BLED OUT" % p.player_name())
	elif players.size() > 1 and p.bleed_left > 0.0:
		message.emit("%s IS DOWN! Revive them!" % p.player_name())
	if standing_players().is_empty():
		trigger_game_over()


## A downed player is up again.
func on_player_revived(p: Node3D) -> void:
	players_changed.emit()
	if is_authority():
		message.emit("%s is back up" % p.player_name())


func coop_value(key: String) -> Variant:
	return coop.get(key, COOP_DEFAULTS[key])


## The colour of the player in join slot i (the HUD's team list and their body).
func player_color(i: int) -> Color:
	var cols: Array = coop_value("colors")
	return Color.html(String(cols[i % cols.size()]))


# ---------------------------------------------------------------- input
func _setup_input() -> void:
	_key("move_forward", KEY_W)
	_key("move_back", KEY_S)
	_key("move_left", KEY_A)
	_key("move_right", KEY_D)
	_key("jump", KEY_SPACE)
	_key("sprint", KEY_SHIFT)
	_key("reload", KEY_R)
	_key("interact", KEY_E)
	_key("melee", KEY_V)
	_key("switch_weapon", KEY_Q)
	_key("weapon_1", KEY_1)
	_key("weapon_2", KEY_2)
	_key("restart", KEY_ENTER)
	_key("menu", KEY_M)
	_mouse("fire", MOUSE_BUTTON_LEFT)
	_mouse("aim", MOUSE_BUTTON_RIGHT)


func _key(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)


func _mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------- debug cheats
## Debug builds only (running from the Godot editor); exported release builds ignore these keys.
## F1 skip to the next boss round · F2 +10,000 points · F3 god mode · F4 kill all normal zombies
## F5 unlock the flooded lower level · F6 freeze all zombies and open every buyable door and
## debris for free (again: unfreeze; the doors stay open)
const CHEAT_POINTS := 10000


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not running or is_game_over:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).physical_keycode
	if key in [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6]:
		cheats_used = true
	match key:
		KEY_F1:
			_cheat_skip_to_boss()
		KEY_F2:
			refund(CHEAT_POINTS)
			message.emit("CHEAT: +%d POINTS" % CHEAT_POINTS)
		KEY_F3:
			if player:
				player.god_mode = not player.god_mode
				message.emit("CHEAT: GOD MODE %s" % ("ON" if player.god_mode else "OFF"))
		KEY_F4:
			for z in get_tree().get_nodes_in_group("zombies"):
				if not z is BossScript:
					z.take_damage(999999.0, false, false)
			message.emit("CHEAT: ZOMBIES KILLED")
		KEY_F5:
			unlock_lower_level()
			message.emit("CHEAT: LOWER LEVEL UNLOCKED")
		KEY_F6:
			zombies_frozen = not zombies_frozen
			if zombies_frozen:
				open_buy_gates()
				message.emit("CHEAT: ZOMBIES FROZEN · GATES OPEN")
			else:
				message.emit("CHEAT: ZOMBIES UNFROZEN")
		_:
			return
	get_viewport().set_input_as_handled()


## Opens every buyable door and debris pile for free (not locked ones, like the lower level's gate).
func open_buy_gates() -> void:
	if nav_region == null:
		return
	for n in nav_region.find_children("*", "", true, false):
		if "opens_zone" in n and n.has_method("force_open") and n.locked_text == "":
			n.force_open()


## Clears the map (no points) and starts the next boss round after a short pause.
func _cheat_skip_to_boss() -> void:
	if boss_config.is_empty():
		message.emit("CHEAT: no boss rounds (data/boss_rounds.json missing)")
		return
	for z in get_tree().get_nodes_in_group("zombies"):
		z.remove_from_group("zombies")
		z.queue_free()
	boss_left.emit()
	zombies_alive = 0
	to_spawn = 0
	var interval := int(boss_config["interval"])
	current_round = (current_round / interval + 1) * interval - 1
	intermission = 1.0
	message.emit("CHEAT: SKIPPING TO ROUND %d" % (current_round + 1))


# ---------------------------------------------------------------- loop
func _process(delta: float) -> void:
	if is_game_over:
		if Input.is_action_just_pressed("restart"):
			play_again()
		elif Input.is_action_just_pressed("menu"):
			to_menu()
		return
	if not running or get_tree().paused or zombies_frozen or not is_authority():
		return

	if instakill_time > 0.0:
		instakill_time -= delta
	if double_points_time > 0.0:
		double_points_time -= delta

	if intermission > 0.0:
		intermission -= delta
		if intermission <= 0.0:
			_begin_round(current_round + 1)
		return

	if to_spawn > 0:
		spawn_timer -= delta
		var max_alive: int = int(lower_config["horde_max_alive"]) if horde_active else MAX_ALIVE
		if spawn_timer <= 0.0 and zombies_alive < max_alive:
			if _spawn_zombie():
				to_spawn -= 1
			spawn_timer = spawn_interval()
	elif zombies_alive <= 0:
		round_ended.emit(current_round)
		intermission = INTERMISSION


func _begin_round(r: int) -> void:
	current_round = r
	if is_boss_round(r):
		to_spawn = 1
		boss_stats = BossScript.stats_for(boss_config, later_bosses + 1 if main_boss_dead else 0)
	else:
		to_spawn = zombie_count_for(r)
	horde_active = is_horde_round(r)
	if horde_active:
		to_spawn += int(zombie_count_for(r) * float(lower_config["horde_size_mult"]))
	drops_this_round = 0
	spawn_timer = 1.0
	# Anyone who bled out last round comes back beside a teammate.
	for p: Node3D in players:
		if p.dead:
			p.respawn()
	round_changed.emit(r)
	if is_boss_round(r):
		# Show the boss's bar (with any health it carried over) from the start of the round.
		var full: int = boss_stats["health"]
		boss_health_changed.emit("BOSS" if main_boss_dead else "MAIN BOSS", boss_health if boss_health >= 0 else full, full)
	if horde_active:
		message.emit("HORDE INCOMING!")


## True if round r, starting now, is a lower-level horde round: every horde_every-th round that
## starts with a player in the lower level, unless it is a boss round.
func is_horde_round(r: int) -> bool:
	var every := int(lower_config["horde_every"])
	if every <= 0 or r % every != 0 or is_boss_round(r):
		return false
	for p: Node3D in players:
		if LevelBuilder.in_lower_level(p.global_position):
			return true
	return false


## Seconds left in the boss round: the boss's time until it retreats, or the full round before
## it has spawned. -1 when it isn't a boss round, or the boss has gone.
func boss_time_left() -> float:
	if not running or not is_boss_round(current_round) or intermission > 0.0:
		return -1.0
	if is_instance_valid(current_boss):
		return current_boss.retreat_left if current_boss.retreats and current_boss.state != current_boss.State.DEAD else -1.0
	if to_spawn > 0:
		return float(boss_stats.get("retreat_seconds", -1.0))
	return -1.0


## True if round r is a boss round (every boss_rounds.json "interval"-th round).
func is_boss_round(r: int) -> bool:
	return not boss_config.is_empty() and r % int(boss_config["interval"]) == 0


## Zombies in round r, scaled up for co-op (data/coop_tuning.json zombie_count_mult).
func zombie_count_for(r: int) -> int:
	var mults: Array = coop_value("zombie_count_mult")
	var n := clampi(players.size(), 1, mults.size())
	return int(round(solo_zombie_count_for(r) * float(mults[n - 1])))


## Zombies in round r for one player (data/difficulty_tuning.json zombie_count_mult), at least 1.
func solo_zombie_count_for(r: int) -> int:
	var n: int
	match r:
		1: n = 6
		2: n = 8
		3: n = 13
		4: n = 18
		_: n = mini(24 + (r - 5) * 4, 150)
	return maxi(1, int(round(n * float(difficulty_value("zombie_count_mult")))))


## A zombie's health in round r (data/difficulty_tuning.json zombie_health_mult).
func zombie_health_for(r: int) -> int:
	var h := 150.0 + 100.0 * (r - 1)
	if r >= 10:
		h = 950.0
		for i in range(r - 9):
			h *= 1.1
	return maxi(1, int(h * float(difficulty_value("zombie_health_mult"))))


## Seconds between spawns this round (data/difficulty_tuning.json spawn_interval_mult / _min).
func spawn_interval() -> float:
	var t := 2.0 * pow(0.95, current_round - 1) * float(difficulty_value("spawn_interval_mult"))
	t = maxf(float(difficulty_value("spawn_interval_min")), t)
	if horde_active:
		t *= float(lower_config["horde_spawn_interval_mult"])
	return t


## A new zombie's pace this round (data/difficulty_tuning.json speed_by_round).
func pick_speed_type() -> String:
	var roll := randf()
	for e: Dictionary in difficulty_value("speed_by_round"):
		if current_round <= int(e["to_round"]):
			var sprint := float(e.get("sprint", 0.0))
			if roll < sprint:
				return "sprint"
			return "run" if roll < sprint + float(e.get("run", 0.0)) else "walk"
	return "run"


func difficulty_value(key: String) -> Variant:
	return difficulty.get(key, DIFFICULTY_DEFAULTS[key])


func _spawn_zombie() -> bool:
	if world == null or standing_players().is_empty():
		return false
	var candidates: Array = []
	for b in barriers:
		if open_zones.has(b.zone) and (not horde_active or b.zone == "lower_level"):
			candidates.append(b)
	if candidates.is_empty():
		return false
	# Windows near any player: sorted by the distance to whoever is nearest each.
	candidates.sort_custom(func(a, b): return nearest_player_distance(a.global_position) < nearest_player_distance(b.global_position))
	var pick = candidates[randi() % mini(4, candidates.size())]
	var z
	if is_boss_round(current_round):
		z = BossScript.new()
		current_boss = z
		var health: int = boss_stats["health"]
		if boss_health >= 0:
			health = boss_health  # damage dealt in earlier fights carries over
		z.configure(boss_stats, "BOSS" if main_boss_dead else "MAIN BOSS", true)
		z.setup(pick, health, boss_stats["speed_type"])
	else:
		z = ZombieScript.new()
		z.setup(pick, zombie_health_for(current_round), pick_speed_type())
	world.add_child(z)
	zombies_alive += 1
	net.zombie_spawned(z)
	return true


# ---------------------------------------------------------------- economy
## Points for who (null: the local player), doubled under Double Points.
func add_points(amount: int, who: Node3D = null) -> void:
	if double_points_time > 0.0:
		amount *= 2
	_change_points(who, amount)


## who (null: the local player) pays cost, if they have it.
func spend(cost: int, who: Node3D = null) -> bool:
	who = who if who else player
	if who == null:
		return false
	if who.points < cost:
		if who.is_local:
			message.emit("Not enough points")
			audio.play("deny_buy")
		return false
	_change_points(who, -cost)
	audio.play("purchase")  # every wall buy, perk, box, Pack-a-Punch and door goes through here
	return true


func refund(amount: int, who: Node3D = null) -> void:
	_change_points(who, amount)


func _change_points(who: Node3D, amount: int) -> void:
	who = who if who else player
	if who == null or not is_instance_valid(who):
		return
	who.points += amount
	if who == player:
		points_changed.emit(who.points, amount)
	player_points_changed.emit(who, who.points)


func is_instakill() -> bool:
	return instakill_time > 0.0


# ---------------------------------------------------------------- zombies
## by: the player who killed it (null: the local player).
func on_zombie_killed(z: Node3D, headshot: bool, melee: bool, award: bool, by: Node3D = null) -> void:
	zombies_alive = maxi(zombies_alive - 1, 0)
	kills += 1
	if headshot:
		headshots += 1
	if award:
		# Kill bonus on top of the +10 the killing hit already gave (take_damage): 60 / 100 / 130 in all.
		if melee:
			add_points(120, by)
		elif headshot:
			add_points(90, by)
		else:
			add_points(50, by)
		_try_drop(z.global_position)


## Called by a boss when it spawns and each time it is hurt.
func on_boss_hurt(boss: Node3D) -> void:
	boss_health = boss.health
	boss_health_changed.emit(boss.boss_name, boss.health, boss.max_health)


## Called when a boss runs out of time and leaves; it comes back next boss round with this health.
func on_boss_retreated(boss: Node3D) -> void:
	zombies_alive = maxi(zombies_alive - 1, 0)
	boss_health = boss.health
	boss_left.emit()
	message.emit("THE BOSS RETREATS... IT WILL BE BACK")
	var drop: String = boss_config.get("retreat_drop", "")
	if drop in POWERUP_KINDS:
		spawn_powerup(drop, boss.retreat_point)


## Called when a boss is killed. Killing the main boss is the main-quest end.
func on_boss_killed(_boss: Node3D) -> void:
	boss_left.emit()
	boss_health = -1  # the next boss is a new one, at full health
	if not main_boss_dead:
		main_boss_dead = true
		main_quest_won.emit()
	else:
		later_bosses += 1


func on_zombie_lost(_z: Node3D) -> void:
	# Zombie fell out of the map: put it back in the queue.
	zombies_alive = maxi(zombies_alive - 1, 0)
	to_spawn += 1


## by: the player whose shot exploded (null: the local player).
func explode(pos: Vector3, radius: float, damage: float, by: Node3D = null) -> void:
	for z in get_tree().get_nodes_in_group("zombies"):
		var d: float = z.global_position.distance_to(pos)
		if d <= radius:
			z.take_damage(damage * (1.0 - 0.5 * d / radius), false, false, by)


# ---------------------------------------------------------------- power-ups
func _try_drop(pos: Vector3) -> void:
	if drops_this_round >= 4:
		return
	if randf() < 0.03:
		drops_this_round += 1
		spawn_powerup(POWERUP_KINDS[randi() % POWERUP_KINDS.size()], pos)


func spawn_powerup(kind: String, pos: Vector3) -> void:
	var p = PowerupScript.new()
	p.kind = kind
	world.add_child(p)
	# 0.9 m above the floor it drops on (pos is at floor level: a zombie's feet). It used to be at
	# y 0.9 everywhere, which put drops on the theatre's raised rows and in the pit out of reach.
	p.global_position = pos + Vector3(0, 0.9, 0)
	net.powerup_spawned(p)


## A power-up was picked up (by: who walked into it). Its effects reach every player.
func apply_powerup(kind: String, _by: Node3D = null) -> void:
	audio.play("powerup_pickup")
	net.broadcast_sound("powerup_pickup")
	match kind:
		"max_ammo":
			for p: Node3D in players:
				p.refill_all_ammo()
			message.emit("MAX AMMO!")
		"insta_kill":
			instakill_time = 30.0
			message.emit("INSTA-KILL!")
		"double_points":
			double_points_time = 30.0
			message.emit("DOUBLE POINTS!")
		"nuke":
			for z in get_tree().get_nodes_in_group("zombies"):
				z.die(false, false, false)
			for p: Node3D in players:
				add_points(400, p)
			message.emit("KABOOM!")
		"carpenter":
			for b in barriers:
				b.repair_all()
			for p: Node3D in players:
				add_points(200, p)
			message.emit("CARPENTER!")


# ---------------------------------------------------------------- map
func open_zone(zone_name: String) -> void:
	if zone_name == "" or open_zones.has(zone_name):
		return
	open_zones[zone_name] = true
	rebake_navigation()


var _rebake_pending := false

func rebake_navigation() -> void:
	if nav_region == null:
		return
	if nav_region.is_baking():
		_rebake_pending = true
	else:
		nav_region.bake_navigation_mesh(true)


func on_bake_finished() -> void:
	if _rebake_pending:
		_rebake_pending = false
		rebake_navigation()


## Opens the flooded lower level: the locked gate at the top of the food court ramp opens and
## its zone's windows start spawning. Story 004's community kill counter calls this.
func unlock_lower_level() -> void:
	if nav_region == null:
		return
	# Searched to any depth: stages 3-5 sit under a node placed by LevelBuilder.MALL_XFORM.
	for n in nav_region.find_children("*", "", true, false):
		if "opens_zone" in n and n.opens_zone == "lower_level":
			n.force_open()


## Move-speed multiplier at pos: data/lower_level.json water_speed in the flood water, else 1.
func water_speed(pos: Vector3) -> float:
	return float(lower_config["water_speed"]) if LevelBuilder.in_water(pos) else 1.0


## The JSON object at path merged over defaults (just the defaults if it is missing or broken).
func _load_json_over(path: String, defaults: Dictionary) -> Dictionary:
	var cfg := defaults.duplicate(true)
	if not FileAccess.file_exists(path):
		push_warning("Game: %s is missing, using defaults" % path)
		return cfg
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_warning("Game: %s is not valid JSON, using defaults" % path)
		return cfg
	cfg.merge(parsed, true)
	return cfg


func _load_lower_config() -> Dictionary:
	var cfg := LOWER_LEVEL_DEFAULTS.duplicate()
	if not FileAccess.file_exists(LOWER_LEVEL_CONFIG):
		push_warning("Game: %s is missing, the lower level has no water slowdown or hordes" % LOWER_LEVEL_CONFIG)
		return cfg
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LOWER_LEVEL_CONFIG))
	if not parsed is Dictionary:
		push_warning("Game: %s is not valid JSON, the lower level has no water slowdown or hordes" % LOWER_LEVEL_CONFIG)
		return cfg
	cfg.merge(parsed, true)
	return cfg


## announce: show "POWER IS ON" (a joiner gets the host's message instead).
func turn_power_on(announce := true) -> void:
	if power_on:
		return
	power_on = true
	power_turned_on.emit()
	if announce:
		message.emit("POWER IS ON")


# ---------------------------------------------------------------- end
func trigger_game_over() -> void:
	if is_game_over:
		return
	is_game_over = true
	running = false
	if not cheats_used and is_authority():
		kill_counter.report(kills, current_round)
	game_over.emit(current_round)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


# ---------------------------------------------------------------- graphics quality
const GRAPHICS_CONFIG := "res://data/graphics_quality.json"
const SETTINGS_FILE := "user://settings.cfg"
const QUALITY_NAMES := ["low", "medium", "high"]


## Loads the presets, then this device's saved choice (or the default: default_mobile on phones and
## on any device running the Compatibility renderer, such as PCs whose graphics can't do Vulkan;
## default_desktop otherwise). A command-line `-- --quality=low` wins, for testing.
func _load_graphics() -> void:
	_graphics_config = _load_json_over(GRAPHICS_CONFIG, {"default_desktop": "high", "default_mobile": "medium",
		"presets": {"high": {}}})
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_FILE)
	var light_renderer := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var fallback: String = _graphics_config["default_mobile"] if touch_mode or light_renderer \
		else _graphics_config["default_desktop"]
	var q: String = cfg.get_value("graphics", "quality", fallback)
	show_fps = cfg.get_value("graphics", "show_fps", false)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			q = a.trim_prefix("--quality=")
	set_quality(q, false)


## Picks a preset (and saves it). The screen-wide parts apply now; the level's lights, effects and
## view distance apply when the next game is built (apply_world_graphics).
func set_quality(q: String, save := true) -> void:
	var presets: Dictionary = _graphics_config["presets"]
	if not presets.has(q):
		q = "high" if presets.has("high") else String(presets.keys()[0])
	quality = q
	graphics = presets[q]
	var vp := get_tree().root
	vp.scaling_3d_scale = float(graphics.get("render_scale", 1.0))
	vp.msaa_3d = _msaa(int(graphics.get("msaa", 2)))
	vp.mesh_lod_threshold = float(graphics.get("lod_threshold", 1.0))
	Engine.max_fps = int(graphics.get("max_fps", 0))
	if save:
		_save_settings()


func set_show_fps(on: bool) -> void:
	show_fps = on
	_save_settings()


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_FILE)
	cfg.set_value("graphics", "quality", quality)
	cfg.set_value("graphics", "show_fps", show_fps)
	cfg.save(SETTINGS_FILE)


static func _msaa(samples: int) -> Viewport.MSAA:
	match samples:
		2: return Viewport.MSAA_2X
		4: return Viewport.MSAA_4X
		8: return Viewport.MSAA_8X
	return Viewport.MSAA_DISABLED


## The level's part of the preset: effects on env, and every light under root fading out with
## distance (and dropping its shadow) as the preset says. Called once the level is built.
func apply_world_graphics(root: Node, env: Environment) -> void:
	env.ssao_enabled = env.ssao_enabled and bool(graphics.get("ssao", true))
	env.glow_enabled = env.glow_enabled and bool(graphics.get("glow", true))
	var fade := float(graphics.get("light_fade_distance", 0.0))
	var shadows := bool(graphics.get("shadows", true))
	for l: Light3D in root.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D:
			continue
		if not shadows:
			l.shadow_enabled = false
		if fade > 0.0:
			l.distance_fade_enabled = true
			l.distance_fade_begin = fade
			l.distance_fade_length = fade * 0.25
			l.distance_fade_shadow = fade * 0.5


## After a game over: the host restarts everyone, solo restarts; a joiner waits for the host.
func play_again() -> void:
	if net.is_host():
		net.restart_session()  # everyone plays again
	elif not net.is_client():
		restart()


## Back to the start menu (leaves a co-op game).
func to_menu() -> void:
	get_tree().paused = false
	reset()
	net.leave()
	get_tree().change_scene_to_file(MENU_SCENE)


## A fresh game: the main scene is built again (from the menu too, when a co-op game starts).
func restart() -> void:
	get_tree().paused = false
	reset()
	net._reset_world()
	get_tree().change_scene_to_file(MAIN_SCENE)
