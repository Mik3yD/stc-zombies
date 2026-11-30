extends SceneTree
## Checks every weapon's fire and reload sounds: they load, automatic fire faster than a shot's
## length never drops a shot or takes the effect voices, every reload sound falls inside its
## reload, and real reloads play their sounds in order (one shell insert per shell on the pump
## shotguns).
## Run: godot --headless --path . -s res://tests/gun_sounds_test.gd
## player.gd, loaded once the game runs (it needs the Game autoload to compile).
var PlayerScript
## [weapon, empty the reserve to leave this many rounds to load (0 = full reload), expected sounds]
const LIVE := [
	["m1911", 0, ["reload_colt_magout", "reload_colt_magin", "reload_colt_slide"]],
	["remington", 3, ["reload_shotgun_insert", "reload_shotgun_insert", "reload_shotgun_insert"]],
	["barrett", 0, ["reload_bolt_boltup", "reload_bolt_boltback", "reload_bolt_insert", "reload_bolt_boltforward", "reload_bolt_boltdown"]],
	["plasma_popper", 0, ["reload_raygun_open", "reload_raygun_out", "reload_raygun_in", "reload_raygun_close"]],
]
var fails := 0
var frame := 0
var live := -1
var heard: Array = []
var was := {}


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _static_checks(game) -> void:
	PlayerScript = game.player.get_script()
	var audio = game.audio
	var models: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_models.json"))["models"]
	for id in audio._weapon_sounds:
		var snd: String = audio._weapon_sounds[id]["fire"]
		_check(audio._streams.has(snd), "%s fire sound '%s' loaded" % [id, snd])
		if audio._streams.has(snd):
			var len: float = audio._streams[snd].get_length()
			_check(len > 0.3 and len < 1.7, "%s shot length %.2f s" % [id, len])
		var events: Array = audio.reload_events(id)
		_check(not events.is_empty(), "%s has reload sounds" % id)
		var m: Dictionary = models.get(id, {})
		var frames: Array = m.get("reload_frames", audio.reload_timeline(id))
		for e in events:
			_check(audio._streams.has(e[1]), "%s reload sound '%s' loaded" % [id, e[1]])
			var times: Array = PlayerScript.reload_sound_times(float(e[0]), frames, m.get("reload_loop", []), 1)
			_check(times.size() == 1 and times[0] >= 0.0 and times[0] <= 1.0,
				"%s '%s' at frame %d is inside the reload %s" % [id, e[1], e[0], str(times)])
	# A frame inside the shell loop comes once per shell, in order.
	var t: Array = PlayerScript.reload_sound_times(19.0, [13, 26], [15, 23], 4)
	_check(t.size() == 4 and t[0] < t[1] and t[1] < t[2] and t[2] < t[3] and t[3] < 1.0, "insert plays once per shell %s" % str(t))
	# 20 MP5 shots in a row: each one must start on a gun voice, leaving effect voices free.
	var all_ok := true
	for i in 20:
		var before: int = audio._gun_next
		audio.play_weapon("mp5", "fire")
		var p: AudioStreamPlayer = audio._gun_players[before]
		all_ok = all_ok and p.playing and p.stream == audio._streams["gun_mp5k"]
	_check(all_ok, "20 mp5 shots in a row all play")
	var busy := 0
	for p in audio._sfx_players:
		if p.playing:
			busy += 1
	_check(busy == 0, "effect voices untouched by gunfire (%d busy)" % busy)


## Notes each sound that starts on an effect voice since the last frame.
func _listen(audio) -> void:
	for p in audio._sfx_players:
		var pos: float = p.get_playback_position() if p.playing else -1.0
		var last: float = was.get(p, -1.0)
		if p.playing and (last < 0.0 or pos < last):
			for n in audio._streams:
				if audio._streams[n] == p.stream and String(n).begins_with("reload_"):
					heard.append(n)
					break
		was[p] = pos


func _process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	var game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	for z in get_nodes_in_group("zombies"):
		z.queue_free()
	if live == -1:
		_static_checks(game)
		live = 0
	if live >= LIVE.size():
		print("DONE fails=%d" % fails)
		return true
	var c: Array = LIVE[live]
	if p.reloading <= 0.0 and heard.is_empty() and was.is_empty():
		p.give_weapon(c[0])
		var w: Dictionary = p.weapons[p.current]
		w["mag"] = 0
		if c[1] > 0:
			w["reserve"] = c[1]
		p.start_reload()
		_check(p.reloading > 0.0, "%s reload started" % c[0])
		for s in game.audio._sfx_players:
			s.stop()
		was[null] = 0.0
		_listen(game.audio)
		p.reloading = p.reload_total  # the frames below start the reload from its first frame
		return false
	_listen(game.audio)
	if p.reloading <= 0.0:
		_check(heard == c[2], "%s reload played %s" % [c[0], str(heard)])
		heard = []
		was = {}
		live += 1
	return false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
