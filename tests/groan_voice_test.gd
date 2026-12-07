extends SceneTree
## Zombie moans (scripts/audio.gd, data/audio.json "groan"): every zombie gets its own voice (its
## own moans from the nine, and its own pitch), a moan follows its zombie as it moves, and stops
## when the zombie dies.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/groan_voice_test.gd
var fails := 0
var step := 0
var t := 0.0
var zs: Array = []
var player_of: AudioStreamPlayer3D


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")


func _process(delta: float) -> bool:
	t += delta
	var game = root.get_node("/root/Game")
	game.cheats_used = true
	if game.player == null or not game.running or t < 3.0:
		return false
	game.player.invulnerable = 1.0
	var audio = game.audio
	match step:
		0:
			game.zombies_frozen = true
			seed(20261206)  # the same voices every run
			for z in get_nodes_in_group("zombies"):
				z.queue_free()
			for i in 6:
				var z = game.ZombieScript.new()
				z.setup(game.barriers[i % game.barriers.size()], 1000, "walk")
				game.world.add_child(z)
				z.global_position = game.player.global_position + Vector3(2.0 + i, 0.1, 0)
				zs.append(z)
			step = 1
		1:
			var pitches := {}
			var sets := {}
			var ok := true
			for z in zs:
				var v: Dictionary = audio.voice_of(z)
				ok = ok and v["sounds"].size() == 2 and v["pitch"] >= 0.82 and v["pitch"] <= 1.18
				ok = ok and audio.voice_of(z) == v  # kept for life
				pitches[snappedf(v["pitch"], 0.001)] = true
				sets[str(v["sounds"])] = true
			_check(audio._groan_sounds.size() == 9, "nine moans to choose from (%d)" % audio._groan_sounds.size())
			_check(ok, "each zombie has two moans and a pitch in range, kept for its life")
			_check(pitches.size() >= 5 and sets.size() >= 4, "zombies sound different (%d pitches, %d moan pairs)" % [pitches.size(), sets.size()])
			for p in audio._groan_players:
				p.stop()
			audio._groan_owner.clear()
			audio._groan(zs[0])
			for p in audio._groan_owner:
				player_of = p
			_check(player_of != null and player_of.playing and is_equal_approx(player_of.pitch_scale / audio.voice_of(zs[0])["pitch"], clampf(player_of.pitch_scale / audio.voice_of(zs[0])["pitch"], 0.97, 1.03)),
				"a moan plays in that zombie's voice")
			audio._groan(zs[0])
			_check(audio._groan_owner.values().count(zs[0]) == 1, "one moan at a time per zombie")
			zs[0].global_position += Vector3(0, 0, 3)
			step = 2
		2:
			_check(player_of.global_position.distance_to(zs[0].global_position) < 0.01, "the moan follows its zombie")
			zs[0].die(false, false, false)
			step = 3
		3:
			_check(not player_of.playing and not audio._groan_owner.has(player_of), "the moan stops when the zombie dies")
			print("DONE fails=%d" % fails)
			return true
	return false
