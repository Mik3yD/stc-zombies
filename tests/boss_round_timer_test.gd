extends SceneTree
## Boss rounds last retreat_seconds (90 s), and a boss that retreats comes back next boss round with
## the health it had left; once killed, the next boss is a new, bigger one at full health.
##  1. Main boss: hurt it, wait for it to retreat; check it lasted 90 s and the round ended, and the
##     HUD countdown read 1:00 thirty seconds in.
##  2. Next boss round: the boss health bar shows the carried health as soon as the round starts,
##     before the boss spawns; the main boss is back with the health it left with. Kill it.
##  3. Next boss round: the 1st later boss at full health. Hurt it, let it retreat (timer cut short).
##  4. Next boss round: the same later boss is back with the health it left with.
## Each retreat (1 and 3, the boss in and still outside its window) leaves a Max Ammo on the navmesh,
## and walking onto it refills the player's ammo.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/boss_round_timer_test.gd
const MAIN_DAMAGE := 5000.0
const LATER_DAMAGE := 10000.0
var t := 0.0
var game
var step := 0
var boss: Node3D
var spawned_at := 0.0
var expected := 0
var fails := 0
var bar_checked := false
var timer_checked := false
var drop: Node3D
## Step to go on to once the retreat's Max Ammo has been checked.
var after_drop := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _find_boss() -> Node3D:
	for z in get_nodes_in_group("zombies"):
		if "boss_name" in z:
			return z
	return null


## Finds the Max Ammo a retreating boss left, and checks it is where the player can get to it.
func _find_drop(who: String) -> void:
	drop = null
	for n in game.world.get_children():
		if "kind" in n and n.kind == "max_ammo" and not n.is_queued_for_deletion():
			drop = n
	check(drop != null, who + " left a Max Ammo when it retreated")
	if drop:
		var floor_pos: Vector3 = drop.global_position - Vector3(0, 0.9, 0)
		var on_nav: Vector3 = NavigationServer3D.map_get_closest_point(game.nav_region.get_navigation_map(), floor_pos)
		check(on_nav.distance_to(floor_pos) < 0.6, "the Max Ammo at %s is on the navmesh (%.2f m off)" % [floor_pos.snapped(Vector3(0.1, 0.1, 0.1)), on_nav.distance_to(floor_pos)])


func _next_boss_round() -> void:
	game._cheat_skip_to_boss()
	boss = null


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running or t < 3.0:
		return false
	p.invulnerable = 1.0
	if t > 1000.0:
		check(false, "finished in time (stuck at step %d)" % step)
		step = 99
	match step:
		0:
			_next_boss_round()
			step = 1
		1, 3, 5, 7:  # wait for the boss to spawn
			if step == 3 and not bar_checked and game.is_boss_round(game.current_round) and game.intermission <= 0.0:
				bar_checked = true
				var bar = game.hud.boss_bar
				check(bar.visible and int(bar.value) == expected and _find_boss() == null,
					"the boss bar shows %d before the boss spawns (%d)" % [int(bar.value), expected])
				check(is_equal_approx(game.boss_time_left(), 90.0), "the countdown starts at %.0f s (90)" % game.boss_time_left())
			boss = _find_boss()
			if boss and boss.is_inside_tree():
				spawned_at = t
				step += 1
				_on_spawn()
		2:  # main boss: wait for it to retreat
			if not timer_checked and t - spawned_at > 30.2:
				timer_checked = true
				var lbl = game.hud.boss_timer_label
				check(lbl.visible and lbl.text in ["1:00", "0:59"], "the countdown reads %s 30 s in (1:00)" % lbl.text)
			if not is_instance_valid(boss) or boss.state == boss.State.DEAD:
				var lasted := t - spawned_at
				check(absf(lasted - 90.0) < 1.0, "the main boss round lasted %.1f s (90 s)" % lasted)
				check(game.boss_health == expected, "it left with %d health (%d)" % [game.boss_health, expected])
				_find_drop("the main boss (in the theatre)")
				after_drop = 25
				step = 20
		20:  # walk onto the drop with no spare ammo
			if drop:
				p.weapons[0]["reserve"] = 0
				p.global_position = drop.global_position - Vector3(0, 0.9, 0)
				p.velocity = Vector3.ZERO
			step = 21
		21:
			check(drop == null or not is_instance_valid(drop), "walking onto the Max Ammo picks it up")
			check(int(p.weapons[0]["reserve"]) > 0, "it refilled the ammo (%d spare)" % int(p.weapons[0]["reserve"]))
			step = after_drop
		25:  # the round ends once the boss has gone
			if game.intermission > 0.0 and game.zombies_alive == 0:
				check(true, "the round ended after the boss retreated")
				_next_boss_round()
				step = 3
		4:  # main boss is back, now kill it
			boss.take_damage(1000000.0, false, false)
			check(game.main_boss_dead and game.boss_health == -1, "killing the main boss resets the carried health")
			_next_boss_round()
			step = 5
		6:  # later boss: wait for it to retreat (timer cut short)
			if not is_instance_valid(boss) or boss.state == boss.State.DEAD:
				check(game.boss_health == expected, "the later boss left with %d health (%d)" % [game.boss_health, expected])
				_find_drop("the later boss (still outside its window)")
				after_drop = 65
				step = 20
		65:
			_next_boss_round()
			step = 7
		8, 99:
			print("DONE fails=%d" % fails)
			return true
	return false


func _on_spawn() -> void:
	var stats: Dictionary = game.BossScript.stats_for(game.boss_config, 0)
	var later: Dictionary = game.BossScript.stats_for(game.boss_config, 1)
	match step:
		2:
			check(boss.health == int(stats["health"]) and boss.boss_name == "MAIN BOSS", "the main boss starts at full health (%d)" % boss.health)
			boss.take_damage(MAIN_DAMAGE, false, false)
			expected = int(stats["health"] - MAIN_DAMAGE)
		4:
			check(boss.health == expected and boss.boss_name == "MAIN BOSS", "the main boss came back with %d health (%d)" % [boss.health, expected])
			check(boss.max_health == int(stats["health"]), "its health bar is out of its full health (%d)" % boss.max_health)
		6:
			check(boss.health == int(later["health"]) and boss.boss_name == "BOSS", "the 1st later boss starts at full health (%d of %d)" % [boss.health, int(later["health"])])
			boss.take_damage(LATER_DAMAGE, false, false)
			expected = int(later["health"] - LATER_DAMAGE)
			boss.retreat_left = 2.0
		8:
			check(boss.health == expected and is_equal_approx(boss.body_size, float(later["size"])),
				"the same later boss came back with %d health (%d), size %.2f" % [boss.health, expected, boss.body_size])
