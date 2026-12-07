extends SceneTree
## The Freesound effects (scripts/audio.gd, data/audio.json, tools/cut_freesound.py) fire when they
## should: a zombie snarls in its own voice as it starts swiping (once per cooldown, cutting off its
## moan); a headshot kill splats; a hit on the player grunts; a board nailed back hammers, but a
## Carpenter's all-at-once repair doesn't; a downed player has zombies feeding at them until they're
## back up; the ambience loops under the music. Also: every sound in data/audio.json loads.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/sound_events_test.gd
var fails := 0
var step := 0
var t := 0.0
var z: Node3D
var z2: Node3D


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")


## The 3D voices of a pool now playing this sound.
func _playing(pool: Array, sound_name: String) -> Array:
	var path := "res://assets/audio/%s.wav" % sound_name
	return pool.filter(func(p): return p.playing and p.stream and p.stream.resource_path == path)


func _any_playing(pool: Array, prefix: String) -> bool:
	for p in pool:
		if p.playing and p.stream and p.stream.resource_path.get_file().begins_with(prefix):
			return true
	return false


func _process(delta: float) -> bool:
	t += delta
	var game = root.get_node("/root/Game")
	game.cheats_used = true
	if game.player == null or not game.running or t < 3.0:
		return false
	var me = game.player
	var audio = game.audio
	match step:
		0:
			me.invulnerable = 1.0
			game.zombies_frozen = true
			for n in get_nodes_in_group("zombies"):
				n.queue_free()
			var missing: Array = []
			var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/audio.json"))
			for s: String in cfg["sounds"]:
				if not audio._streams.has(s):
					missing.append(s)
			_check(missing.is_empty(), "every sound in data/audio.json loads %s" % str(missing))
			_check(audio._ambience.playing and audio._ambience.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,
				"the ambience loops under the music")
			z = game.ZombieScript.new()
			z.setup(game.barriers[0], 1000, "walk")
			game.world.add_child(z)
			z.global_position = me.global_position + Vector3(3, 0.1, 0)
			audio._groan(z)
			z.attacking = true
			step = 1
		1:
			var snarl := _any_playing(audio._attack_players, "zombie_attack_")
			var p: AudioStreamPlayer3D = null
			for v in audio._attack_players:
				if v.playing:
					p = v
			_check(snarl and p and absf(p.pitch_scale / audio.voice_of(z)["pitch"] - 1.0) <= 0.031,
				"a zombie snarls in its own voice as it starts swiping")
			_check(not audio._groan_owner.values().has(z), "the snarl cuts off its moan")
			for v in audio._attack_players:
				v.stop()
			z.attacking = false
			step = 2
		2:
			z.attacking = true  # swiping again straight away: still inside the cooldown
			step = 3
		3:
			_check(not _any_playing(audio._attack_players, "zombie_attack_"), "no second snarl inside the cooldown")
			for v in audio._death_players:
				v.stop()
			z.die(true, false, false)
			step = 4
		4:
			_check(_playing(audio._death_players, "headshot").size() == 1, "a headshot kill splats")
			for v in audio._sfx_players:
				v.stop()
			me.invulnerable = 0.0
			me.take_hit(10)
			_check(audio._sfx_players.any(func(v): return v.playing and v.stream.resource_path.ends_with("player_hurt.wav")),
				"a hit on the player grunts")
			me.invulnerable = 1.0
			for v in audio._death_players:
				v.stop()
			var b = game.barriers[0]
			b.remove_board()
			b.repair_board()
			_check(_any_playing(audio._death_players, "board_hammer_"), "a board nailed back hammers")
			for v in audio._death_players:
				v.stop()
			b.remove_board()
			b.remove_board()
			b.repair_all()
			_check(not _any_playing(audio._death_players, "board_hammer_"), "a Carpenter repair doesn't hammer")
			me.downed = true
			step = 5
		5:
			var loop: AudioStreamPlayer3D = audio._downed_players.get(me)
			_check(loop != null and loop.playing and loop.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,
				"zombies feed at a downed player")
			me.downed = false
			step = 6
		6:
			_check(audio._downed_players.is_empty(), "the feeding stops when they're back up")
			print("DONE fails=%d" % fails)
			return true
	return false
