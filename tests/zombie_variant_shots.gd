extends SceneTree
## Screenshots of the zombie variants (data/zombie_variants.json) and the boss variant, lined up in
## the theatre's cross aisle: standing, walking toward the camera, and close-ups.
## Run windowed: godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/zombie_variant_shots.gd -- <output dir>
const Variants := preload("res://scripts/zombie_variants.gd")
const LINE_Z := 14.5
const FLOOR_Y := 0.0
var t := 0.0
var out_dir := ""
var zombies: Array = []
var boss
var cam: Camera3D
var light: OmniLight3D
var shots := 0
var walking := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://scenes/main.tscn")


func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("variants_%s.png" % name))
	print("SHOT ", name)


func _process(delta: float) -> bool:
	t += delta
	var game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running or game.nav_region.is_baking() or t < 3.0:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	game.intermission = 100.0
	p.global_position = Vector3(0, -1.5, 3.0)
	for zz in get_nodes_in_group("zombies"):
		if not zz in zombies and zz != boss:
			zz.remove_from_group("zombies")
			zz.queue_free()
	if zombies.is_empty():
		var list: Array = Variants.config()["variants"]
		for i in list.size():
			var z = game.ZombieScript.new()
			z.setup(game.barriers[0], 100000, "walk")
			z.set_meta("force_variant", list[i])
			game.world.add_child(z)
			z.global_position = Vector3(-5.6 + i * 1.6, FLOOR_Y, LINE_Z)
			z.rotation.y = 0.0
			z.state = z.State.CHASE
			z.set_physics_process(false)
			zombies.append(z)
		boss = game.BossScript.new()
		boss.configure(game.BossScript.stats_for(game.boss_config, 0), "BOSS", false)
		boss.setup(game.barriers[0], 100000, "walk")
		game.world.add_child(boss)
		boss.global_position = Vector3(4.2, FLOOR_Y, LINE_Z + 0.3)
		boss.rotation.y = 0.0
		boss.state = boss.State.CHASE
		boss.set_physics_process(false)
		game.zombies_alive = 7
		cam = Camera3D.new()
		cam.fov = 55.0
		game.world.add_child(cam)
		cam.current = true
		light = OmniLight3D.new()
		light.light_energy = 2.5
		light.omni_range = 14.0
		game.world.add_child(light)
		light.global_position = Vector3(0, 3.0, 11.5)
		print("VARIANTS ", zombies.map(func(z): return z.variant.get("name")), " boss ", boss.variant.get("name"))
		return false
	# Walk them in place (no physics) so the walk cycles, limps and postures show.
	for z in zombies + [boss]:
		z.velocity = Vector3(0, 0, -1.2) if walking else Vector3.ZERO
		z.rotation.y = 0.0  # facing the camera (-z)
	var k := t - 3.0
	var plan := [
		[1.0, "line_idle", Vector3(-0.6, 1.7, 9.0), Vector3(-0.6, 0.9, LINE_Z), false],
		[2.5, "line_walk", Vector3(-0.6, 1.7, 9.0), Vector3(-0.6, 0.9, LINE_Z), true],
		[3.3, "line_walk_b", Vector3(-0.6, 1.7, 9.0), Vector3(-0.6, 0.9, LINE_Z), true],
		[4.1, "close_left", Vector3(-4.0, 1.4, 11.6), Vector3(-4.0, 1.0, LINE_Z), true],
		[4.9, "close_right", Vector3(-0.8, 1.4, 11.6), Vector3(-0.8, 1.0, LINE_Z), true],
		[5.7, "boss", Vector3(3.2, 1.8, 10.6), Vector3(4.2, 1.5, LINE_Z + 0.3), true],
		[6.5, "boss_back", Vector3(5.2, 2.6, 17.6), Vector3(4.2, 1.6, LINE_Z + 0.3), true],
		[7.3, "boss_head", Vector3(3.6, 2.6, 12.4), Vector3(4.2, 2.5, LINE_Z + 0.3), true],
	]
	if shots >= plan.size():
		return true
	var s: Array = plan[shots]
	walking = s[4]
	cam.global_position = s[2]
	cam.look_at(s[3])
	if k > s[0]:
		_shot(s[1])
		shots += 1
	return false
