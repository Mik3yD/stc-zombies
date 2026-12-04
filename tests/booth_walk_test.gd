extends SceneTree
## Row L's middle seats are ripped out. A zombie through the projection booth window drops onto the
## floor there, walks (at its own speed) along the row to the stair aisle on the player's side, then
## goes down and reaches the player.
## Sends one zombie at a time, with the player on the east side, the west side and in the middle of
## the cross aisle, as a walker and as a runner, and with the player standing on row L itself.
## Also checks the row is clear from one stair aisle to the other, so players can run along it.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/booth_walk_test.gd
const CASES := [
	[Vector3(5.0, 0.1, 14.5), 1.0, "walk"],
	[Vector3(-5.0, 0.1, 14.5), -1.0, "walk"],
	[Vector3(5.0, 0.1, 14.5), 1.0, "run"],
	[Vector3(-5.0, 0.1, 14.5), -1.0, "run"],
	[Vector3(0.0, 0.1, 14.5), 0.0, "run"],
	[Vector3(2.4, 4.95, 27.7), 0.0, "walk"],  # on row L itself: it comes along the row to them
]
const ROW_FLOOR := 4.95
const ROW_Z := 27.8
const REACH := 3.0
const TIME_LIMIT := 60.0
const SEAT_EDGE_X := 2.8  ## row L's ripped-out middle runs x -2.8..2.8; the aisles are beyond
var t := 0.0
var game
var booth
var current := -1
var zombie: Node3D
var started := 0.0
var walked := false
var lowest_on_row := INF
var highest_on_row := -INF
var row_dist := 0.0
var row_time := 0.0
var last_pos := Vector3.ZERO
var checked_row := false
var exit_x := 0.0
var fails := 0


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
	var p = game.player
	if p == null or not game.running or t < 3.0:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	game.intermission = 100.0
	for z in get_nodes_in_group("zombies"):
		if z != zombie:
			z.remove_from_group("zombies")
			z.queue_free()
	if booth == null:
		for b in game.barriers:
			if not b.row_exits.is_empty():
				booth = b
		check(booth != null and booth.row_exits.size() == 2, "the booth window has 2 crawl exits")
		if booth == null:
			return true
	if not checked_row:
		checked_row = true
		_check_row_clear()
	if current >= 0:
		p.global_position = CASES[current][0]
		p.velocity = Vector3.ZERO
	if zombie == null:
		current += 1
		if current >= CASES.size():
			print("DONE fails=%d" % fails)
			return true
		booth.repair_all()
		zombie = game.ZombieScript.new()
		zombie.setup(booth, 100000, CASES[current][2])
		game.world.add_child(zombie)
		game.zombies_alive = 2  # not the round's last zombie, which sprints
		started = t
		walked = false
		lowest_on_row = INF
		highest_on_row = -INF
		row_dist = 0.0
		row_time = 0.0
		exit_x = 0.0
		return false
	var zp: Vector3 = zombie.global_position
	if zombie.state == zombie.State.ROW_WALK:
		if walked and absf(zp.x) < SEAT_EDGE_X - 0.6:
			row_dist += Vector2(zp.x - last_pos.x, zp.z - last_pos.z).length()
			row_time += delta
		walked = true
		if absf(zp.x) < SEAT_EDGE_X:
			lowest_on_row = minf(lowest_on_row, zp.y)
			highest_on_row = maxf(highest_on_row, zp.y)
		exit_x = zombie.row_exit.x
		last_pos = zp
	var d := zp.distance_to(CASES[current][0])
	var on_row: bool = CASES[current][0].y > 4.0
	var arrived: bool = zombie.attacking if on_row else d < REACH
	if arrived or t - started > TIME_LIMIT:
		var c: Array = CASES[current]
		var name := "player x=%.0f %s:" % [c[0].x, c[2]]
		check(walked, name + " walked along row L")
		check(walked and lowest_on_row > ROW_FLOOR - 0.05 and highest_on_row < ROW_FLOOR + 0.2,
			name + " walked on the row's floor (y %.2f..%.2f)" % [lowest_on_row, highest_on_row])
		var v := row_dist / maxf(row_time, 0.001)
		check(row_time > 0.3 and absf(v - zombie.speed) < 0.15,
			name + " walked at its own speed (%.2f m/s over %.1f s, speed %.2f)" % [v, row_time, zombie.speed])
		if c[1] != 0.0:
			check(signf(exit_x) == c[1], name + " used the aisle on the player's side (x %.2f)" % exit_x)
		check(arrived, name + " reached the player in %.0f s (%.1f m away)" % [t - started, d])
		zombie.remove_from_group("zombies")
		zombie.queue_free()
		zombie = null
	return false


## Sweeps a player-sized capsule along row L from the west stair aisle to the east one: nothing
## solid may be in the way (the ripped-out seats' leftovers have no collision).
func _check_row_clear() -> void:
	var space: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	var blocked := []
	var x := -3.6
	while x <= 3.6:
		q.transform = Transform3D(Basis.IDENTITY, Vector3(x, ROW_FLOOR + 0.05 + 0.8, ROW_Z - 0.1))
		if not space.intersect_shape(q, 1).is_empty():
			blocked.append("%.1f" % x)
		x += 0.2
	check(blocked.is_empty(), "row L is clear from aisle to aisle (blocked at x %s)" % [", ".join(blocked)])
