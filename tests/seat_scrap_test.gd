extends SceneTree
## A zombie knocked off the east stair aisle onto the top rows' seats (where booth zombies used to
## get stuck: the seat backs there had a navmesh scrap of their own, connected to nothing) finds
## its way back to the aisle and reaches the player.
## Starts a chasing zombie on the seats just east of the aisle, with the player at the top of the
## west stair aisle, at the bottom of the east one and in the east exit lobby.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/seat_scrap_test.gd
const STUCK_SPOT := Vector3(4.8, 5.0, 25.8)  ## on row J's seats, east of the east aisle (x 3.64)
const PLAYER_SPOTS := [Vector3(-3.64, 4.95, 27.5), Vector3(3.6, 0.1, 14.5), Vector3(7.5, 0.1, 31.5)]
const REACH := 3.0
const TIME_LIMIT := 25.0
var t := 0.0
var game
var current := -1
var zombie: Node3D
var started := 0.0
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
	if p == null or not game.running or game.nav_region.is_baking() or t < 3.0:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	game.intermission = 100.0
	for z in get_nodes_in_group("zombies"):
		if z != zombie:
			z.remove_from_group("zombies")
			z.queue_free()
	if current >= 0:
		p.global_position = PLAYER_SPOTS[current]
		p.velocity = Vector3.ZERO
	if zombie == null:
		current += 1
		if current >= PLAYER_SPOTS.size():
			print("DONE fails=%d" % fails)
			return true
		var map: RID = game.nav_region.get_navigation_map()
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			current -= 1  # the baked navmesh isn't in the map yet
			return false
		var near := NavigationServer3D.map_get_closest_point(map, STUCK_SPOT)
		if current == 0:
			var flat := Vector2(near.x - STUCK_SPOT.x, near.z - STUCK_SPOT.z).length()
			check(flat > 0.5, "no navmesh on the seat backs (nearest point (%.2f, %.2f, %.2f))" % [near.x, near.y, near.z])
		zombie = game.ZombieScript.new()
		zombie.setup(game.barriers[0], 100000, "walk")
		game.world.add_child(zombie)
		zombie.global_position = STUCK_SPOT
		zombie.state = zombie.State.CHASE
		zombie.collision_mask = 1 | 8
		game.zombies_alive = 1
		started = t
		return false
	var d: float = zombie.global_position.distance_to(p.global_position)
	if d < REACH or t - started > TIME_LIMIT:
		var zp: Vector3 = zombie.global_position
		check(d < REACH, "player at %s: reached in %.0f s (%.1f m away, zombie at (%.1f, %.1f, %.1f))" % [PLAYER_SPOTS[current], t - started, d, zp.x, zp.y, zp.z])
		zombie.remove_from_group("zombies")
		zombie.queue_free()
		zombie = null
	return false
