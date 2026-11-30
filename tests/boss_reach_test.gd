extends SceneTree
## Regression test: a boss from each theatre window reaches the player. At size 2.0 (3.6 m tall)
## the boss got stuck under the 3.2 m hallway ceilings behind the theatre and never arrived.
## Sends the main boss and a 5th later boss (the biggest growth, capped by max_size) from every
## theatre window, one at a time, and checks each gets within REACH of the player in TIME_LIMIT.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/boss_reach_test.gd
const PLAYER := Vector3(2.0, 0.1, 14.5)
const REACH := 3.5
const TIME_LIMIT := 60.0
const LATER_INDEXES := [0, 5]
var t := 0.0
var game
var cases := []
var current := -1
var boss: Node3D
var started := 0.0
var fails := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running or t < 3.0:
		return false
	p.invulnerable = 1.0
	p.global_position = PLAYER
	p.velocity = Vector3.ZERO
	game.to_spawn = 0
	game.intermission = 100.0
	for z in get_nodes_in_group("zombies"):
		if z != boss:
			z.remove_from_group("zombies")
			z.queue_free()
	if cases.is_empty():
		for b in game.barriers:
			if b.zone == "theatre":
				for li in LATER_INDEXES:
					cases.append([b, li])
		print("CASES ", cases.size())
	if boss == null or not is_instance_valid(boss):
		current += 1
		if current >= cases.size():
			print("DONE cases=%d fails=%d" % [cases.size(), fails])
			return true
		var b = cases[current][0]
		var stats: Dictionary = game.BossScript.stats_for(game.boss_config, cases[current][1])
		boss = game.BossScript.new()
		boss.configure(stats, "TEST", false)
		boss.setup(b, 100000, stats["speed_type"])
		game.world.add_child(boss)
		game.zombies_alive = 1
		started = t
		return false
	var d: float = boss.global_position.distance_to(PLAYER)
	var age := t - started
	if d < REACH or age > TIME_LIMIT:
		var b = cases[current][0]
		var ok := d < REACH
		if not ok:
			fails += 1
		print("%s window=%s later=%d size=%.2f height=%.2f reached in %.0f s, ended %.1f m away at %s" % [
			"PASS" if ok else "FAIL", b.global_position.snapped(Vector3(0.1, 0.1, 0.1)), cases[current][1],
			boss.body_size, 1.8 * boss.body_size, age, d, boss.global_position.snapped(Vector3(0.1, 0.1, 0.1))])
		boss.remove_from_group("zombies")
		boss.queue_free()
		boss = null
	return false
