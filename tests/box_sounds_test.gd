extends SceneTree
## Checks the Mystery Box sounds: the deny sound with too few points; the jingle while it spins,
## stopped by the lid closing when the gun is taken; and the teddy bear's giggle then "bye bye"
## when the box moves. Runs at 4x speed.
## Run: godot --headless --path . -s res://tests/box_sounds_test.gd
var fails := 0
var box
var step := 0
var wait := 0.0
var heard: Array = []
var was := {}
var tries := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


## Notes each box-related sound that starts, on the shared effect voices or the box's own.
func _listen(game) -> void:
	var players: Array = []
	players.append_array(game.audio._sfx_players)
	players.append(box.voice)
	for p in players:
		var pos: float = p.get_playback_position() if p.playing else -1.0
		var last: float = was.get(p, -1.0)
		var stream = p.stream
		if p.playing and (last < 0.0 or pos < last or was.get([p], null) != stream):
			for n in game.audio._streams:
				if game.audio._streams[n] == stream and (String(n).begins_with("box_") or n == "deny_buy" or n == "purchase"):
					heard.append(n)
					break
		was[p] = pos
		was[[p]] = stream


func _process(delta: float) -> bool:
	var game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	if box == null:
		Engine.time_scale = 4.0
		for n in game.world.get_children():
			if "offered_id" in n:
				box = n
		return false
	_listen(game)
	wait -= delta
	if wait > 0.0:
		return false
	match step:
		0:  # too few points
			game.points = 100
			heard = []
			box.interact(p)
			wait = 0.2
			step = 1
		1:
			_check(heard == ["deny_buy"] and box.state == 0, "too few points: deny sound, box stays shut %s" % str(heard))
			game.points = 50000
			heard = []
			box.uses = 0
			box.interact(p)
			wait = 0.2
			step = 2
		2:
			_check(box.voice.playing and heard == ["purchase", "box_open"], "paying opens the box with the jingle %s" % str(heard))
			_check(box.voice.global_position.distance_to(box.global_position) < 1.5, "jingle plays from the box")
			wait = 3.6
			step = 3
		3:
			_check(box.state == 2, "box offers a gun")
			heard = []
			box.interact(p)
			wait = 0.2
			step = 4
		4:
			_check(heard == ["box_close"], "taking the gun closes the lid with its sound, the jingle stops %s" % str(heard))
			step = 5
		5:  # spin until the teddy bear turns up (15% a spin after the third)
			if box.state == 0:
				# Headless with --fixed-fps, frames run faster than real time but sounds play in real
				# time, so earlier spins' "purchase" sounds are still playing and fill every shared
				# effect voice; Audio.play() then drops the refund and "bye bye". Free them each spin.
				for v in game.audio._sfx_players:
					v.stop()
				box.uses = 10
				heard = []
				tries += 1
				box.interact(p)
				wait = 3.6
				step = 6
		6:
			if box.state == 3:
				_check(heard.slice(-2) == ["purchase", "box_teddy_giggle"], "teddy bear: refund and giggle %s" % str(heard))
				wait = 2.6
				step = 7
			else:
				if box.state == 2:
					box.interact(p)
				if tries > 60:
					_check(false, "teddy bear turned up")
					step = 8
				else:
					step = 5
		7:
			_check(heard.slice(-2) == ["box_bye_bye", "box_close"], "box moves: bye bye, then the lid shuts at the new spot %s" % str(heard))
			step = 8
		8:
			Engine.time_scale = 1.0
			print("DONE fails=%d" % fails)
			return true
	return false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
