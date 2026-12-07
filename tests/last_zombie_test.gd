extends SceneTree
## The round's last zombie: with last_zombie_speed off ("", data/zombie_movement.json) it keeps
## walking; with it set to sprint (the feature switched back on) the last one sprints. While more
## are still to spawn, nobody speeds up.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/last_zombie_test.gd
var fails := 0
var step := 0
var t := 0.0
var zs: Array = []


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _process(delta: float) -> bool:
	t += delta
	var game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running or t < 3.0:
		return false
	p.invulnerable = 1.0
	match step:
		0:
			for z in get_nodes_in_group("zombies"):
				z.queue_free()
			game.zombies_alive = 0
			game.to_spawn = 5  # more to come: nobody is the last
			game.spawn_timer = 1000.0
			for i in 3:
				var z = game.ZombieScript.new()
				z.setup(game.barriers[i], 1000, "walk")
				game.world.add_child(z)
				game.zombies_alive += 1
				zs.append(z)
			step = 1
			t = 3.0
		1:
			if t < 3.5:
				return false
			zs[0].die(false, false, false)
			zs[1].die(false, false, false)
			_check(game.zombies_alive == 1, "one zombie left alive")
			step = 2
		2:
			_check(not zs[2].is_last and zs[2].speed_type == "walk", "with more still to spawn it keeps walking")
			game.to_spawn = 0
			step = 3
		3:
			var z = zs[2]
			_check(z.is_last and z.speed_type == "walk", "with the last-zombie sprint off, the last one keeps walking (%s)" % z.speed_type)
			z._move["last_zombie_speed"] = "sprint"  # switch the feature back on
			z.is_last = false
			step = 4
		4:
			var z = zs[2]
			z._move["last_zombie_speed"] = ""
			_check(z.is_last and z.speed_type == "sprint" and is_equal_approx(z.speed, z.SPEEDS["sprint"]) and is_equal_approx(z.agent.max_speed, z.speed),
				"the last zombie sprints (speed %.1f, %s)" % [z.speed, z.speed_type])
			print("DONE fails=%d" % fails)
			return true
	return false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
