extends SceneTree
## Screenshots a boss coming in through the east exit door and out of the east hallway into the
## theatre (where a 2.0-size boss used to get stuck under the 3.2 m ceiling).
## Run windowed: godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/boss_hall_shots.gd -- <output dir>
const PLAYER := Vector3(3.0, 0.1, 14.5)
const LOOK_AT := Vector3(7.8, 1.4, 21.0)
const SHOTS := [22.0, 25.0, 28.0, 31.0]
var t := 0.0
var out_dir := ""
var boss: Node3D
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
	if p == null or not game.running or t < 3.0:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	game.intermission = 100.0
	p.global_position = PLAYER
	p.velocity = Vector3.ZERO
	var to: Vector3 = LOOK_AT - (PLAYER + Vector3(0, 1.6, 0))
	p.rotation.y = atan2(-to.x, -to.z)
	p.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	for z in get_nodes_in_group("zombies"):
		if z != boss:
			z.remove_from_group("zombies")
			z.queue_free()
	if boss == null:
		for b in game.barriers:
			if b.zone == "theatre" and b.global_position.z > 30.0:
				var stats: Dictionary = game.BossScript.stats_for(game.boss_config, 0)
				boss = game.BossScript.new()
				boss.configure(stats, "MAIN BOSS", false)
				boss.setup(b, int(stats["health"]), stats["speed_type"])
				game.world.add_child(boss)
				game.zombies_alive = 1
				started = t
		return false
	if k < SHOTS.size() and t - started >= SHOTS[k]:
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("boss_hall_%02ds.png" % int(SHOTS[k])))
		print("SHOT %ds boss at %s" % [int(SHOTS[k]), boss.global_position.snapped(Vector3(0.1, 0.1, 0.1))])
		k += 1
	return k >= SHOTS.size()
