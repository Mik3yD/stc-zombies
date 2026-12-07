extends SceneTree
## Four-player co-op on one machine: three extra players (driven by their controls, as teammates on
## other devices will be) join the local one. Checks each player's own points, zombies going for
## the nearest player standing, the co-op zombie count, downing, reviving, bleeding out and coming
## back next round, the box gun belonging to whoever paid, and game over only once nobody stands.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/coop_test.gd   (prints DONE fails=N)

var t := 0.0
var game
var main
var stage := 0
var fails := 0
var mates: Array = []
var zombie: Node3D
var half_checked := false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	game.cheats_used = true
	if game.player == null or not game.running:
		return false
	main = current_scene
	match stage:
		0:
			game.zombies_frozen = true  # no rounds or spawns while we set things up
			for i in 3:
				mates.append(main.add_player(i + 1, false))
			stage = 1
			t = 0.0
		1:
			if t < 0.5:
				return false
			var p1 = game.player
			var p2 = mates[0]
			var p3 = mates[1]
			var p4 = mates[2]
			check(game.players.size() == 4, "four players joined (%d)" % game.players.size())
			var four := int(round(game.solo_zombie_count_for(1) * 2.5))
			check(game.zombie_count_for(1) == four, "round 1 has 2.5x the zombies with four (%d)" % game.zombie_count_for(1))
			check(not p2.camera.current and p1.camera.current, "only the local player's camera is live")
			check(p2.body_root != null and p1.body_root == null, "teammates have a body, the local player doesn't")
			# Points: each player's own.
			var before1: int = p1.points
			game.add_points(50, p2)
			check(p2.points == 550 and p1.points == before1, "points go to who earned them (p2 %d, p1 %d)" % [p2.points, p1.points])
			check(not game.spend(1000, p3) and p3.points == 500, "p3 can't spend points they don't have")
			check(game.spend(500, p3) and p3.points == 0 and p1.points == before1, "p3 spends their own points")
			# A zombie goes for the nearest standing player.
			p4.global_position = Vector3(6, 0.1, 10)
			var b = game.barriers[0]
			zombie = load("res://scripts/zombie.gd").new()
			zombie.setup(b, 150, "walk")
			game.world.add_child(zombie)
			zombie.global_position = p4.global_position + Vector3(1.5, 0, 0)
			game.zombies_alive += 1
			check(game.nearest_player(zombie.global_position) == p4, "nearest standing player is p4")
			# Hits on it pay whoever shot.
			var p4_before: int = p4.points
			zombie.take_damage(10, false, false, p4)
			check(p4.points == p4_before + 10 and p1.points == before1, "a hit pays the shooter (p4 +%d)" % (p4.points - p4_before))
			zombie.take_damage(9999, true, false, p4)
			check(p4.points == p4_before + 10 + 10 + 90, "the kill pays the killer (p4 +%d)" % (p4.points - p4_before))
			# p2 goes down: the game goes on, and p2 is bleeding out.
			p2.invulnerable = 0.0
			p2.take_hit(1000)
			check(p2.downed and not game.is_game_over, "p2 down, game goes on")
			check(absf(p2.bleed_left - 30.0) < 0.1, "p2 bleeds out in 30 s (%.1f)" % p2.bleed_left)
			check(game.nearest_player(p2.global_position) != p2, "zombies don't go for a downed player")
			# p3 revives p2 by holding interact next to them.
			p3.global_position = p2.global_position + Vector3(0.8, 0, 0)
			p3.ctl.press("interact")
			stage = 2
			t = 0.0
		2:
			var p2 = mates[0]
			var p3 = mates[1]
			if t < 2.0:
				return false
			if not half_checked:
				half_checked = true
				check(p2.downed and p2.revive_progress > 1.0, "p2 half revived after 2 s (%.1f)" % p2.revive_progress)
				return false
			if t < 4.6:
				return false
			check(not p2.downed and p2.health > 0.0, "p3 revived p2 after holding 4 s")
			p3.ctl.release("interact")
			# p2 goes down again and nobody helps: bleeds out.
			p2.invulnerable = 0.0
			p2.take_hit(1000)
			p2.bleed_left = 0.5
			stage = 3
			t = 0.0
		3:
			if t < 1.0:
				return false
			var p2 = mates[0]
			check(p2.dead and not p2.downed and not game.is_game_over, "p2 bled out, game goes on")
			check(not p2.visible and p2.collision_layer == 0, "a bled-out player is gone from the map")
			# Next round: back in with a pistol.
			game._begin_round(game.current_round + 1)
			check(not p2.dead and p2.visible and p2.current_weapon_id() == "m1911", "p2 back next round with a pistol")
			# The box: only the buyer takes the gun.
			var box: Node = null
			for n in game.world.find_children("*", "", true, false):
				if n.has_method("get_prompt") and "offered_id" in n:
					box = n
					break
			check(box != null, "found the mystery box")
			if box:
				var p3 = mates[1]
				p3.points = 2000
				box.interact(p3)
				box.state = box.State.OFFERING
				box.offered_id = "ray_gun" if "ray_gun" in load("res://scripts/weapons.gd").DATA else box.offered_id
				check(box.get_prompt(game.player) == "", "the box's gun isn't offered to someone who didn't pay")
				box.interact(game.player)
				check(not game.player.has_weapon(box.offered_id) or box.offered_id == "m1911", "p1 can't take p3's gun")
				var id: String = box.offered_id
				box.interact(p3)
				check(p3.has_weapon(id), "p3 takes the gun they paid for (%s)" % id)
			# Everyone down but one; then the last one: game over.
			for p in [mates[0], mates[1], mates[2]]:
				p.invulnerable = 0.0
				p.take_hit(1000)
			check(not game.is_game_over, "one still standing: game goes on")
			game.player.invulnerable = 0.0
			game.player.take_hit(1000)
			check(game.is_game_over, "nobody standing: game over")
			print("DONE fails=%d" % fails)
			quit()
	return false
