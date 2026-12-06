extends SceneTree
## The cineplex escalators: stopped until the power is on, then the up one carries a player standing
## still up it and the down one carries them down, their steps moving; and zombies get between the
## walkway and the lobby both ways by the escalators or the stairs beside the up one.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/escalator_test.gd
const RIDE_TIME := 2.0
const REACH := 3.0
const ZOMBIE_TIME := 45.0
var t := 0.0
var game
var stage := 0
var fails := 0
var up_esc
var down_esc
var start := Vector3.ZERO
var tread_start := Vector3.ZERO
var cases: Array = []  # [name, zombie start, player spot, routes it should take (any one)]
var current := -1
var zombie: Node3D
var rode := {}
var stairs_top := Vector3.ZERO
var stairs_bottom := Vector3.ZERO


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z).normalized()


## A point on the middle of an escalator, just above its treads.
func _middle(e) -> Vector3:
	return (e.top + e.bottom) * 0.5 + Vector3(0, 0.15, 0)


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	game.intermission = 100.0
	for z in get_nodes_in_group("zombies"):
		if z != zombie:
			z.remove_from_group("zombies")
			z.queue_free()
	match stage:
		0:  # open every zone (the escalator debris too), then wait for the rebake
			game.points = 100000
			for n in game.nav_region.find_children("*", "", true, false):
				if "opens_zone" in n:
					n.interact(p)
			up_esc = root.find_child("EscalatorUp", true, false)
			down_esc = root.find_child("EscalatorDown", true, false)
			_check(up_esc != null and down_esc != null, "found both escalators")
			if up_esc == null or down_esc == null:
				print("DONE fails=%d" % fails)
				return true
			stage = 1
			t = 0.0
		1:
			if t < 15.0:
				return false
			# Before the power: standing on the up escalator goes nowhere.
			start = _middle(up_esc)
			p.global_position = start
			p.velocity = Vector3.ZERO
			tread_start = up_esc.steps[3][0].global_position
			stage = 2
			t = 0.0
		2:
			if t < RIDE_TIME:
				return false
			var moved: float = p.global_position.distance_to(start)
			_check(moved < 0.25, "no power: the up escalator stands still (rider moved %.2f m)" % moved)
			_check(up_esc.steps[3][0].global_position.distance_to(tread_start) < 0.01, "no power: its steps stand still")
			game.power_on = true
			game.power_turned_on.emit()
			start = _middle(up_esc)
			p.global_position = start
			p.velocity = Vector3.ZERO
			tread_start = up_esc.steps[3][0].global_position
			stage = 3
			t = 0.0
		3:
			if t < RIDE_TIME:
				return false
			var rise: float = p.global_position.y - start.y
			_check(rise > 0.3, "powered: the up escalator carries a rider up (%.2f m higher)" % rise)
			var step_move: Vector3 = up_esc.steps[3][0].global_position - tread_start
			_check(step_move.y > 0.1 or up_esc.steps[3][0].global_position.distance_to(tread_start) > 0.5, "powered: its steps travel up (%s)" % str(step_move.snapped(Vector3(0.01, 0.01, 0.01))))
			start = _middle(down_esc)
			p.global_position = start
			p.velocity = Vector3.ZERO
			stage = 4
			t = 0.0
		4:
			if t < RIDE_TIME:
				return false
			var drop: float = start.y - p.global_position.y
			_check(drop > 0.3, "powered: the down escalator carries a rider down (%.2f m lower)" % drop)
			# Zombie routes, each way, from just past each escalator's ends.
			var up_down := _flat(up_esc.bottom - up_esc.top)
			var dn_down := _flat(down_esc.bottom - down_esc.top)
			var up_hi: Vector3 = up_esc.top - up_down * 2.5 + Vector3(0, 0.1, 0)
			var up_lo: Vector3 = up_esc.bottom + up_down * 2.5 + Vector3(0, 0.1, 0)
			var dn_hi: Vector3 = down_esc.top - dn_down * 1.2 + Vector3(0, 0.1, 0)
			var dn_lo: Vector3 = down_esc.bottom + dn_down * 2.5 + Vector3(0, 0.1, 0)
			# The carpeted stairs run beside the up escalator, 1.95 m to its side (cineplex_walkway.gd).
			var side := Vector3(-up_down.z, 0, up_down.x)
			stairs_top = up_esc.top - side * 1.95
			stairs_bottom = up_esc.bottom - side * 1.95
			cases = [
				["walkway down the stairs to the lobby", stairs_top - up_down * 1.0 + Vector3(0, 0.1, 0), stairs_bottom + up_down * 2.0 + Vector3(0, 0.1, 0), ["stairs"]],
				["walkway down to the lobby by the up escalator and stairs", up_hi, up_lo, ["EscalatorUp", "stairs"]],
				["walkway down to the lobby by the down escalator", dn_hi, dn_lo, ["EscalatorDown"]],
				["lobby up to the walkway by the up escalator and stairs", up_lo, up_hi, ["EscalatorUp", "stairs"]],
				["lobby up to the walkway by the down escalator", dn_lo, dn_hi, ["EscalatorDown"]],
			]
			stage = 5
		5:
			if zombie == null or not is_instance_valid(zombie):
				current += 1
				if current >= cases.size():
					print("DONE fails=%d" % fails)
					return true
				zombie = game.ZombieScript.new()
				zombie.setup(game.barriers[0], 100000, "walk")
				game.world.add_child(zombie)
				zombie.global_position = cases[current][1]
				zombie.state = zombie.State.CHASE
				zombie.collision_mask = 1 | 8
				game.zombies_alive = 1
				rode = {}
				t = 0.0
				return false
			var spot: Vector3 = cases[current][2]
			p.global_position = spot
			p.velocity = Vector3.ZERO
			for e in [up_esc, down_esc]:
				if e.belt.overlaps_body(zombie):
					rode[e.name] = true
			var zp: Vector3 = zombie.global_position
			var on_line := Geometry3D.get_closest_point_to_segment(zp, stairs_top, stairs_bottom)
			if Vector2(zp.x - on_line.x, zp.z - on_line.z).length() < 0.8 and zp.y < -0.5 and zp.y > -5.0:
				rode["stairs"] = true
			var d: float = zombie.global_position.distance_to(spot)
			if d < REACH or t > ZOMBIE_TIME:
				var how: String = ", ".join(rode.keys()) if not rode.is_empty() else "neither escalator nor the stairs"
				var took_route := false
				for r: String in cases[current][3]:
					took_route = took_route or rode.has(r)
				_check(d < REACH and took_route, "zombie, %s: reached the player in %.0f s via %s (ended %.1f m away)" % [cases[current][0], t, how, d])
				zombie.remove_from_group("zombies")
				zombie.queue_free()
				zombie = null
	return false
