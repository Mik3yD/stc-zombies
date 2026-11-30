extends SceneTree
## Screenshots the projection booth: the beam on the screen, the booth window from the front, then a
## zombie coming through the booth window and its shadow on the screen.
## Run windowed: godot --path . --resolution 1280x720 -s res://tests/booth_shots.gd -- <output dir>
var t := 0.0
var out_dir := ""
var game
var booth: Node3D
var zombie: Node3D
var shots_done := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://scenes/main.tscn")


func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name, " zombie=", zombie.global_position if is_instance_valid(zombie) else Vector3.ZERO)


## Stand at pos looking along yaw (0 = at the screen, PI = at the back wall), pitch up/down.
func _look(p, pos: Vector3, yaw: float, pitch: float) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.rotation.y = yaw
	p.head.rotation.x = pitch


func _process(delta: float) -> bool:
	t += delta
	game = root.get_node("/root/Game")
	# Test runs never count toward the live community kill counter. Set every frame: restart() clears it.
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	if booth == null:
		for b in game.barriers:
			if b.global_position.y > 3.0 and absf(b.global_position.z - 28.5) < 0.5:
				booth = b
		for z in get_nodes_in_group("zombies"):
			z.queue_free()
		game.zombies_alive = 0
		print("BOOTH ", booth.global_position if booth else "missing")
	# Keep the room clear of anything but the test zombie.
	for z in get_nodes_in_group("zombies"):
		if z != zombie:
			z.queue_free()
	var plan := [
		[2.0, "screen_beam", Vector3(0, 0.1, 14.5), 0.0, 0.05],
		[2.6, "booth_from_front", Vector3(0, -1.5, 3.0), PI, 0.22],
		[3.2, "booth_close", Vector3(0, 4.1, 23.5), PI, 0.05],
	]
	for s in plan:
		if t > s[0] - 0.4 and not shots_done.has(s[1]):
			_look(p, s[2], s[3], s[4])
			if t > s[0]:
				_shot(s[1])
				shots_done[s[1]] = true
			return false
	if zombie == null and booth:
		zombie = game.ZombieScript.new()
		zombie.setup(booth, 100000, "walk")
		game.world.add_child(zombie)
		game.zombies_alive += 1
	# Then the zombie walks up to the window, tears the boards off and climbs through.
	var k := int((t - 3.6) / 1.5)
	var name := "zombie_%02d" % k
	if k >= 0 and k < 12 and not shots_done.has(name):
		var front: bool = k % 3 == 2
		if front:
			_look(p, Vector3(0, -1.5, 3.0), PI, 0.22)
		else:
			_look(p, Vector3(0, 0.1, 14.5), 0.0, 0.05)
		if t - 3.6 - k * 1.5 > 0.3:
			_shot(name + ("_booth" if front else "_screen"))
			shots_done[name] = true
	return t > 3.6 + 12 * 1.5 + 0.5
