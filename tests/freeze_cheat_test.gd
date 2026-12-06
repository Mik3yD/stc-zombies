extends SceneTree
## The F6 debug cheat: zombies stand still and do no harm, none spawn and the round waits, and every
## buyable door and debris pile opens for free (locked ones stay shut); F6 again lets them move.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/freeze_cheat_test.gd
const FROZEN_TIME := 4.0
var t := 0.0
var stage := 0
var fails := 0
var game
var spots := {}
var hp := 0.0
var spawn_left := 0
var points := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _press_f6() -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F6
	ev.keycode = KEY_F6
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	root.push_input(up)


func _doors() -> Array:
	return game.nav_region.find_children("*", "", true, false).filter(func(n): return "opens_zone" in n)


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	var p = game.player
	if p == null or not game.running:
		return false
	match stage:
		0:  # wait for the first zombies to be up and coming
			if get_nodes_in_group("zombies").size() < 3 or t < 12.0:
				return false
			points = game.points
			_press_f6()
			stage = 1
			t = 0.0
		1:  # the next frame: note where everyone is, then stand the player among them
			_check(game.zombies_frozen, "F6 turns the freeze on")
			for z in get_nodes_in_group("zombies"):
				spots[z] = z.global_position
			var first: Node3D = spots.keys()[0]
			p.global_position = first.global_position + Vector3(0.8, 0.2, 0)
			hp = p.health
			spawn_left = game.to_spawn
			stage = 2
			t = 0.0
		2:
			if t < FROZEN_TIME:
				return false
			var moved := 0.0
			for z: Node3D in spots:
				if is_instance_valid(z):
					moved = maxf(moved, Vector2(z.global_position.x - spots[z].x, z.global_position.z - spots[z].z).length())
			_check(moved < 0.3, "frozen zombies stay put (most moved %.2f m in %.0f s)" % [moved, FROZEN_TIME])
			_check(p.health >= hp, "a frozen zombie beside the player does no harm (hp %.0f -> %.0f)" % [hp, p.health])
			_check(game.to_spawn == spawn_left, "no zombies spawn while frozen (%d left -> %d)" % [spawn_left, game.to_spawn])
			_check(game.points == points, "the doors cost nothing (%d -> %d points)" % [points, game.points])
			var shut_buyable := 0
			var open_locked := 0
			for d in _doors():
				if d.locked_text == "" and not d.opened:
					shut_buyable += 1
				if d.locked_text != "" and d.opened:
					open_locked += 1
			_check(shut_buyable == 0 and _doors().size() > 0, "every buyable door and debris is open (%d of %d still shut)" % [shut_buyable, _doors().size()])
			_check(open_locked == 0, "locked doors stay shut (%d opened)" % open_locked)
			p.global_position = Vector3(0, 0.2, 0)
			_press_f6()
			stage = 3
			t = 0.0
		3:
			if t < FROZEN_TIME:
				return false
			_check(not game.zombies_frozen, "F6 again turns the freeze off")
			var moved := 0.0
			for z: Node3D in spots:
				if is_instance_valid(z):
					moved = maxf(moved, Vector2(z.global_position.x - spots[z].x, z.global_position.z - spots[z].z).length())
			_check(moved > 1.0, "unfrozen zombies move again (most moved %.2f m)" % moved)
			print("DONE fails=%d" % fails)
			return true
	return false
