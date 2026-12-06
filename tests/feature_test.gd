extends SceneTree
## Calls every buyable directly and checks the results. Run headless with --fixed-fps 60.
var t := 0.0
var step := 0
var game
var fails := 0
var box

func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")

func check(cond: bool, what: String) -> void:
	printerr(("PASS " if cond else "FAIL ") + what)
	if not cond: fails += 1

func find(prop: String, value) -> Node:
	for n in game.nav_region.find_children("*", "", true, false) + game.world.get_children():
		if prop in n and n.get(prop) == value:
			return n
	return null

func _process(delta: float) -> bool:
	game = root.get_node("/root/Game")
	# Test runs never count toward the live community kill counter. Set every frame: restart() clears it.
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running: return false
	# Timed from when the game starts: the first navmesh bake runs in real time, so how many
	# fixed-fps frames pass before it is done varies from run to run.
	t += delta
	p.invulnerable = 1.0
	match step:
		0:
			game.points = 100000
			find("opens_zone", "cineplex").interact(p)
			find("opens_zone", "cineplex_ground").interact(p)
			step = 1
		1:
			if t > 6.0:
				check(game.open_zones.has("cineplex") and game.open_zones.has("cineplex_ground"), "doors open zones")
				check(find("opens_zone", "food_court") == null, "the Mall Entrance is closed, not for sale")
				var open_ways: Array = game.barriers.filter(func(b): return b.open)
				check(open_ways.size() == 4 and open_ways.all(func(b): return b.boards == 0 and b.get_prompt(p) == ""), "4 open auditorium ways in, nothing to rebuild")
				var perk = find("perk_id", "tough_nut")
				check(perk.get_prompt(p).contains("power"), "perk needs power: " + perk.get_prompt(p))
				for n in game.nav_region.find_children("*", "", true, false):
					if n.has_method("get_prompt") and n.get_prompt(p) == "Press E to turn on the power":
						n.interact(p)
				check(game.power_on, "power switch")
				perk.interact(p)
				check(p.has_perk("tough_nut") and p.max_health == 250, "Tough Nut gives 250 hp")
				find("perk_id", "fast_hands").interact(p)
				find("perk_id", "rapid_fire").interact(p)
				find("perk_id", "second_chance").interact(p)
				check(p.perks.size() == 4, "all 4 perks bought")
				var wb = find("weapon_id", "mp5")
				wb.interact(p)
				check(p.has_weapon("mp5") and p.weapons.size() == 2, "wall buy MP5")
				p.weapons[p.current]["reserve"] = 0
				wb.interact(p)
				check(p.weapons[p.current]["reserve"] == 150, "wall buy ammo refill")
				for n in game.nav_region.find_children("*", "", true, false):
					if n.has_method("upgrade_current") == false and "busy" in n:
						n.interact(p)
				check(p.is_upgraded("mp5") and p.weapons[p.current]["reserve"] == 300, "Pack-a-Punch upgrades MP5")
				box = null
				for n in game.world.get_children():
					if "offered_id" in n: box = n
				box.interact(p)
				check(box.state == 1, "box rolling")
				step = 2
		2:
			if t > 11.0:
				check(box.state == 2 and box.offered_id != "", "box offers " + str(box.offered_id))
				var id = box.offered_id
				box.interact(p)
				check(p.has_weapon(id), "took box weapon")
				game.apply_powerup("double_points")
				var before = game.points
				game.add_points(10)
				check(game.points - before == 20, "double points")
				game.barriers[0].remove_board(); game.barriers[0].remove_board()
				game.apply_powerup("carpenter")
				check(game.barriers[0].boards == 6, "carpenter repairs boards")
				game.apply_powerup("nuke")
				check(get_nodes_in_group("zombies").size() == 0, "nuke clears zombies")
				p.weapons[0]["reserve"] = 0
				game.apply_powerup("max_ammo")
				check(p.weapons[0]["reserve"] > 0, "max ammo")
				# Self revive
				p.invulnerable = 0.0
				p.take_hit(1000)
				check(p.downed and not game.is_game_over and p.perks.is_empty(), "second chance self-revive")
				step = 3
		3:
			if t > 19.0:
				check(not p.downed and p.health == 100, "revived")
				p.invulnerable = 0.0
				p.take_hit(1000)
				check(game.is_game_over, "game over without revive perk")
				game.restart()
				t = 0.0
				step = 4
		4:
			if t < 3.0: return false
			check(not game.is_game_over and game.points == 500 and game.player.weapons.size() == 1, "restart resets the game")
			printerr("DONE fails=", fails)
			return true
	return false
