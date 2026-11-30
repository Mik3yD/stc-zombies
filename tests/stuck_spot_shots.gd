extends SceneTree
## Screenshots the theatre's east side aisle by the M14 (where zombies used to get stuck) while
## zombies from every theatre window come to the player in the pit below it.
## Run windowed: godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/stuck_spot_shots.gd -- <output dir>
const PLAYER := Vector3(7.6, -1.6, 8.5)
const LOOK_AT := Vector3(8.0, 0.2, 15.5)
const SHOTS := [4.0, 7.0, 10.0, 13.0, 16.0, 19.0]
var t := 0.0
var out_dir := ""
var started := -1.0
var k := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://scenes/main.tscn")


func _process(delta: float) -> bool:
	t += delta
	var game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running or t < 5.0:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	p.global_position = PLAYER
	p.velocity = Vector3.ZERO
	var to: Vector3 = LOOK_AT - (PLAYER + Vector3(0, 1.6, 0))
	p.rotation.y = atan2(-to.x, -to.z)
	p.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	if started < 0.0:
		started = t
		for z in get_nodes_in_group("zombies"):
			z.queue_free()
		game.zombies_alive = 0
		for b in game.barriers:
			if b.zone != "theatre":
				continue
			for i in 2:
				var z = game.ZombieScript.new()
				z.setup(b, 100000, "run")
				game.world.add_child(z)
				z.global_position = b.inside_point() + b.global_transform.basis.x * (i - 0.5) * 0.8
				z.state = z.State.CHASE
				z.collision_mask = 1 | 8
				game.zombies_alive += 1
		return false
	if k < SHOTS.size() and t - started >= SHOTS[k]:
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("aisle_%02ds.png" % int(SHOTS[k])))
		var near := 0
		for z in get_nodes_in_group("zombies"):
			if z.global_position.distance_to(PLAYER) < 3.0:
				near += 1
		print("SHOT %ds: %d zombies within 3 m, unstick %s" % [int(SHOTS[k]), near, game.ZombieScript.unstick_counts])
		k += 1
	return k >= SHOTS.size()
