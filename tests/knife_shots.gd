extends SceneTree
## Screenshots the knife: a slash through the air, then the lunge into a zombie, each at
## several moments; logs the sound each one played.
## Run windowed: godot --path . --resolution 1280x720 -s res://tests/knife_shots.gd -- <output dir>
var t := 0.0
var out_dir := ""
var step := 0
var started := -1.0
var zombie: Node3D
## [name, lunge at a zombie?, moments after the knife starts (s)]
const MOVES := [["slash", false, [0.0, 0.1, 0.2, 0.3, 0.4]], ["lunge", true, [0.0, 0.15, 0.3, 0.45, 0.6]]]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://scenes/main.tscn")


func _heard(game) -> String:
	for p in game.audio._sfx_players:
		if p.playing:
			for n in game.audio._streams:
				if String(n).begins_with("knife") and game.audio._streams[n] == p.stream:
					return n
	return "-"


func _process(delta: float) -> bool:
	t += delta
	var game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running or t < 2.0:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	if step >= MOVES.size():
		return true
	var m: Array = MOVES[step]
	# Stand in the cross aisle facing the screen; for the lunge, hold one zombie just ahead.
	p.global_position = Vector3(0, 0.1, 14.5)
	p.velocity = Vector3.ZERO
	p.rotation.y = 0.0
	p.head.rotation.x = -0.05
	for z in get_nodes_in_group("zombies"):
		if z != zombie:
			z.queue_free()
	if m[1]:
		if zombie == null:
			zombie = game.ZombieScript.new()
			zombie.setup(game.barriers[0], 100000, "walk")
			game.world.add_child(zombie)
			game.zombies_alive += 1
			return false
		zombie.global_position = Vector3(0, 0.1, 13.2)
	if started < 0.0:
		started = t
		p._melee()
		print("KNIFE ", m[0], " sound=", _heard(game), " frames=", p.knife_frames, " time=", p.knife_time)
	var k := 0
	for at in m[2]:
		var name := "%s_%d.png" % [m[0], int(at * 100)]
		if t - started >= at and not FileAccess.file_exists(out_dir.path_join(name)):
			root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name))
		k += 1
	if t - started > m[2][-1] + 0.4:
		_check_back(p, m[0])
		step += 1
		started = -1.0
	return false


func _check_back(p, name: String) -> void:
	print("AFTER ", name, " gun_visible=", p.gun_root.visible, " knife_visible=", p.knife_model.visible)
