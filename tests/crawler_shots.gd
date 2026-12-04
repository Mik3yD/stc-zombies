extends SceneTree
## Screenshots of a zombie crawling after its legs were shot out: from the side, from the front and
## from above. Run windowed: godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/crawler_shots.gd -- <output dir>
const ZOMBIE_AT := Vector3(-6.0, -1.6, 2.5)
## [name, seconds after it drops, camera position, look at (relative to the zombie)]
const SHOTS := [
	["1_side", 0.6, Vector3(0.0, 0.5, -2.6), Vector3(0, 0.25, 0)],
	["2_side_later", 1.4, Vector3(0.0, 0.5, -2.6), Vector3(0, 0.25, 0)],
	["3_front", 2.2, Vector3(2.4, 0.3, 0.0), Vector3(0, 0.3, 0)],
	["4_above", 3.0, Vector3(1.2, 2.0, -1.2), Vector3(0, 0.2, 0)],
	["5_player_view", 5.5, Vector3(0, 0, 0), Vector3(0, 0.3, 0)],
]
var t := 0.0
var out_dir := ""
var z
var dropped := -1.0
var step := 0
var cam: Camera3D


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
	if p == null or not game.running or game.nav_region.is_baking() or t < 3.0:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	game.intermission = 100.0
	for zz in get_nodes_in_group("zombies"):
		if zz != z:
			zz.remove_from_group("zombies")
			zz.queue_free()
	if z == null:
		z = game.ZombieScript.new()
		z.setup(game.barriers[0], 150, "walk")
		game.world.add_child(z)
		z.global_position = ZOMBIE_AT
		z.state = z.State.CHASE
		z.collision_mask = 1 | 8
		game.zombies_alive = 1
		return false
	if dropped < 0.0:
		z.become_crawler()
		dropped = t
	# The player stands still at the far end so the zombie crawls past the side cameras.
	var target := Vector3(3.0, -1.5, 2.5)
	if step >= SHOTS.size():
		return true
	var s: Array = SHOTS[step]
	p.global_position = target
	p.velocity = Vector3.ZERO
	var look: Vector3 = z.global_position + s[3]
	if s[0] == "5_player_view":
		if cam != null:
			cam.current = false
			p.camera.current = true
		var to: Vector3 = look - p.camera.global_position
		p.rotation.y = atan2(-to.x, -to.z)
		p.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	else:
		# A free camera, so the player's body doesn't get in the way of the low shots.
		if cam == null:
			cam = Camera3D.new()
			cam.fov = 60.0
			game.world.add_child(cam)
		cam.current = true
		cam.global_position = z.global_position + s[2]
		cam.look_at(look)
	if t - dropped > s[1]:
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("crawler_%s.png" % s[0]))
		print("SHOT ", s[0])
		step += 1
	return false
