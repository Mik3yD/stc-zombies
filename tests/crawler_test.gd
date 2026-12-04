extends SceneTree
## Zombies shot in the legs without being killed drop and crawl.
## Shoots with the player's own aim-and-fire code (M1911, no spread) at a zombie in the theatre pit:
## - leg shots: it crawls once its legs have taken leg_damage_fraction of its health, not before;
## - body shots: it never crawls;
## - a crawler lies low, crawls to the player and attacks;
## - a shot at a crawler's head is a headshot;
## - a boss shot in the legs keeps walking.
## Run: godot --headless --path . --fixed-fps 60 -s res://tests/crawler_test.gd
const W := preload("res://scripts/weapons.gd")
const HP := 150
const PLAYER_AT := Vector3(0.0, -1.5, 2.5)
const ZOMBIE_AT := Vector3(-6.0, -1.6, 2.5)
var t := 0.0
var game
var p
var step := 0
var wait := 0.0
var z
var fails := 0
var move: Dictionary


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _spawn(boss := false) -> Node:
	var zz = (game.BossScript if boss else game.ZombieScript).new()
	if boss:
		zz.configure(game.BossScript.stats_for(game.boss_config, 0), "BOSS", false)
		zz.setup(game.barriers[0], 100000, "walk")
	else:
		zz.setup(game.barriers[0], HP, "walk")
	game.world.add_child(zz)
	zz.global_position = ZOMBIE_AT
	zz.state = zz.State.CHASE
	zz.collision_mask = 1 | 8
	game.zombies_alive = 1
	return zz


## Points the camera at pos and fires one M1911 shot straight at it.
func _shoot_at(pos: Vector3) -> void:
	var eye: Vector3 = p.camera.global_position
	var to: Vector3 = pos - eye
	p.rotation.y = atan2(-to.x, -to.z)
	p.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	p.camera.force_update_transform()
	p._shoot_ray(W.DATA["m1911"], false, 0.0)


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	game.cheats_used = true
	p = game.player
	if p == null or not game.running or game.nav_region.is_baking() or t < 3.0:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	game.intermission = 100.0
	if move.is_empty():
		move = JSON.parse_string(FileAccess.get_file_as_string("res://data/zombie_movement.json"))["crawler"]
	for zz in get_nodes_in_group("zombies"):
		if zz != z:
			zz.remove_from_group("zombies")
			zz.queue_free()
	p.global_position = PLAYER_AT
	p.velocity = Vector3.ZERO
	wait -= delta
	if wait > 0.0:
		return false
	match step:
		0:
			z = _spawn()
			wait = 0.3
		1:
			# Leg shots: 40 each; it needs leg_damage_fraction of 150.
			var need := HP * float(move["leg_damage_fraction"])
			var shots := 0
			while not z.legless and z.state != z.State.DEAD and shots < 10:
				_shoot_at(z.global_position + Vector3(0, 0.4, 0))
				shots += 1
			check(z.legless, "leg shots made it crawl (after %d shots, %.0f leg damage, needs %.0f)" % [shots, z.leg_damage, need])
			check(z.state != z.State.DEAD, "it was still alive when it dropped (%d health)" % z.health)
			check(shots == int(ceil(need / 40.0)), "it dropped on the first shot that took its legs past %.0f (shot %d)" % [need, shots])
			wait = 4.0
		2:
			var hp: Vector3 = z.head_position()
			var up: float = hp.y - z.global_position.y
			check(up > 0.1 and up < 0.8, "crawling, its head is low but above the floor (%.2f m up)" % up)
			check(z.global_position.x > ZOMBIE_AT.x + 1.5, "it crawled toward the player (x %.1f from %.1f)" % [z.global_position.x, ZOMBIE_AT.x])
			check(z.current_anim == "crawler", "it plays the crawler clip (%s)" % z.current_anim)
			check(absf(z.speed - float(move["speed"])) < 0.01, "it crawls at %.1f m/s" % z.speed)
			wait = 12.0
		3:
			var d: float = Vector2(z.global_position.x - p.global_position.x, z.global_position.z - p.global_position.z).length()
			check(z.attacking or d < 1.6, "it reached the player and attacks (%.1f m away)" % d)
			_shoot_at(z.head_position())
			check(z.hit_region(z.head_position()) == "head", "a shot at a crawler's head counts as a headshot")
			var shots := 1
			while z.state != z.State.DEAD and shots < 20:
				_shoot_at(z.head_position())
				shots += 1
			check(z.state == z.State.DEAD, "shots at its head killed it (%d shots)" % shots)
			z = null
			wait = 0.5
		4:
			z = _spawn()
			wait = 0.3
		5:
			for i in 3:
				_shoot_at(z.global_position + Vector3(0, 1.1, 0))
			check(not z.legless and z.state != z.State.DEAD, "3 body shots: still standing (%d health)" % z.health)
			z.die(false, false, false)
			z = null
			wait = 0.5
		6:
			z = _spawn(true)
			wait = 0.3
		7:
			for i in 6:
				_shoot_at(z.global_position + Vector3(0, 0.4, 0))
			check(not z.legless, "a boss shot in the legs keeps walking")
			z.die(false, false, false)
			z = null
			print("DONE fails=%d" % fails)
			return true
	step += 1
	return false
