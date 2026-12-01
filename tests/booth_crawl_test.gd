extends SceneTree
## A zombie through the projection booth window drops onto row L's seats, clambers along them to
## the stair aisle on the player's side, then walks down and reaches the player.
## Sends one zombie at a time, with the player on the east side, the west side and in the middle of
## the cross aisle, as a walker and as a runner.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/booth_crawl_test.gd
const CASES := [
	[Vector3(5.0, 0.1, 14.5), 1.0, "walk"],
	[Vector3(-5.0, 0.1, 14.5), -1.0, "walk"],
	[Vector3(5.0, 0.1, 14.5), 1.0, "run"],
	[Vector3(-5.0, 0.1, 14.5), -1.0, "run"],
	[Vector3(0.0, 0.1, 14.5), 0.0, "run"],
]
const REACH := 3.0
const TIME_LIMIT := 60.0
const SEAT_EDGE_X := 2.8  ## row L's middle seats run x -2.8..2.8; the aisles are beyond
var t := 0.0
var game
var booth
var current := -1
var zombie: Node3D
var started := 0.0
var crawled := false
var lowest_on_seats := INF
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
			if not b.crawl_exits.is_empty():
				booth = b
		check(booth != null and booth.crawl_exits.size() == 2, "the booth window has 2 crawl exits")
		if booth == null:
			return true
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
		game.zombies_alive = 1
		started = t
		crawled = false
		lowest_on_seats = INF
		exit_x = 0.0
		return false
	var zp: Vector3 = zombie.global_position
	if zombie.state == zombie.State.CRAWLING:
		crawled = true
		if absf(zp.x) < SEAT_EDGE_X:
			lowest_on_seats = minf(lowest_on_seats, zp.y)
		exit_x = zombie.crawl_exit.x
	var d := zp.distance_to(CASES[current][0])
	if d < REACH or t - started > TIME_LIMIT:
		var c: Array = CASES[current]
		var name := "player x=%.0f %s:" % [c[0].x, c[2]]
		check(crawled, name + " clambered along the seats")
		check(lowest_on_seats >= 4.95 + 0.4, name + " stayed up on the seats (lowest y %.2f)" % lowest_on_seats)
		if c[1] != 0.0:
			check(signf(exit_x) == c[1], name + " used the aisle on the player's side (x %.2f)" % exit_x)
		check(d < REACH, name + " reached the player in %.0f s (%.1f m away)" % [t - started, d])
		zombie.remove_from_group("zombies")
		zombie.queue_free()
		zombie = null
	return false
