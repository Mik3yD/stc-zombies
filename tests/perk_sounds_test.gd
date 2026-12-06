extends SceneTree
## Checks the perk machine sounds: no jingle from an unpowered machine; once powered, each
## machine's own jingle now and then; and buying each perk plays purchase, the vend clunk and
## its jingle from the machine, then the drinking sound.
## Run: godot --headless --path . -s res://tests/perk_sounds_test.gd
var fails := 0
var machines: Array = []
var step := 0
var wait := 0.0
var idx := 0
var heard: Array = []
var was := {}


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _listen(game) -> void:
	var players: Array = []
	players.append_array(game.audio._sfx_players)
	for m in machines:
		players.append(m.voice)
		players.append(m.vend_voice)
	for p in players:
		var pos: float = p.get_playback_position() if p.playing else -1.0
		var stream = p.stream
		if p.playing and (was.get(p, -1.0) < 0.0 or pos < was[p] or was.get([p]) != stream):
			for n in game.audio._streams:
				if game.audio._streams[n] == stream and (String(n).begins_with("perk_") or n == "purchase"):
					heard.append(n)
					break
		was[p] = pos
		was[[p]] = stream


## Stops a player the test itself silences and marks it silent, so whatever it plays next is
## heard as a new sound. A machine may replay on the very frame the test stops it, and a
## restart's position need not read lower than the last one seen, so the position check alone
## would miss it.
func _silence(p) -> void:
	p.stop()
	was[p] = -1.0


func _process(delta: float) -> bool:
	var game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	if machines.is_empty():
		for n in game.nav_region.find_children("*", "Node3D", true, false):
			if "perk_id" in n and "voice" in n:
				machines.append(n)
		_check(machines.size() >= 4, "found %d perk machines" % machines.size())
		game.audio._perk_jingle["chance"] = 1.0
		return false
	_listen(game)
	wait -= delta
	if wait > 0.0:
		return false
	match step:
		0:  # before the power: only Second Chance (needs no power) may play
			heard = []
			for m in machines:
				m.jingle_timer = 0.0
			wait = 0.2
			step = 1
		1:
			var expect := ["perk_jingle_second_chance"] if not game.power_on else []
			_check(game.power_on or heard == expect, "unpowered machines stay quiet, Second Chance plays %s" % str(heard))
			for m in machines:
				_silence(m.voice)
			game.power_on = true
			game.power_turned_on.emit()
			heard = []
			for m in machines:
				m.jingle_timer = 0.0
			wait = 0.2
			step = 2
		2:
			var want := []
			for m in machines:
				want.append("perk_jingle_" + m.perk_id)
			heard.sort()
			want.sort()
			_check(heard == want, "powered: each machine plays its own jingle %s" % str(heard))
			for m in machines:
				_silence(m.voice)
				m.jingle_timer = 100.0
			step = 3
		3:  # buy each perk
			if idx >= machines.size():
				step = 5
				return false
			var m = machines[idx]
			# Headless audio runs far slower than --fixed-fps game time, so no sound ends during
			# the test: free the shared pool, or the last buy's drink finds every voice busy.
			for sp in game.audio._sfx_players:
				_silence(sp)
			_silence(m.vend_voice)
			game.points = 50000
			heard = []
			m.interact(p)
			wait = 0.8
			step = 4
		4:
			var m = machines[idx]
			# The vend and the jingle start together, so their order is not checked.
			var ok: bool = heard.size() == 4 and heard[0] == "purchase" and heard[3] == "perk_drink" 				and heard.has("perk_vend") and heard.has("perk_jingle_" + m.perk_id)
			_check(ok and p.has_perk(m.perk_id), "buying %s: %s" % [m.perk_id, str(heard)])
			_silence(m.voice)
			idx += 1
			step = 3
		5:
			print("DONE fails=%d" % fails)
			return true
	return false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
