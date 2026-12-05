extends SceneTree
## Screenshots of the Cineplex's upper walkway and atrium, to compare with Mikey's photos.
## Run windowed: godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/cineplex_shots.gd -- <output dir>
## World positions (stage 2 is built in world coordinates, south of the theatre).
const SHOTS := [
	["1_from_alcove", Vector3(0.0, 0.1, 32.5), Vector3(0.0, 2.0, 50.0)],
	["2_east_along_walkway", Vector3(4.0, 0.1, 38.0), Vector3(25.0, 2.0, 45.0)],
	["3_west_to_mall_passage", Vector3(4.0, 0.1, 38.5), Vector3(-15.0, 2.0, 46.0)],
	["4_down_escalator_top", Vector3(10.5, 0.1, 43.5), Vector3(17.0, -2.0, 51.0)],
	["5_up_escalator_top", Vector3(-4.5, 0.1, 49.0), Vector3(-7.0, -3.0, 60.0)],
	["6_sculptures", Vector3(8.0, 0.1, 42.0), Vector3(6.0, 6.5, 62.0)],
	["7_east_end", Vector3(24.0, 0.1, 50.0), Vector3(34.0, 2.5, 52.0)],
	["8_across_atrium", Vector3(25.0, 0.1, 55.0), Vector3(0.0, 1.0, 70.0)],
	["9_mall_passage", Vector3(-4.0, 0.1, 41.0), Vector3(-11.0, 1.5, 37.0)],
	["10_alcove_12", Vector3(30.0, 0.1, 55.5), Vector3(37.0, 1.4, 56.2)],
	["11_alcove_11", Vector3(27.0, 0.1, 49.0), Vector3(33.0, 1.4, 44.0)],
	["12_alcove_10", Vector3(18.5, 0.1, 42.5), Vector3(20.8, 1.4, 34.5)],
	["13_alcove_9", Vector3(10.5, 0.1, 39.0), Vector3(14.6, 1.4, 33.0)],
	["14_alcove_7", Vector3(-12.0, 0.1, 49.0), Vector3(-19.5, 1.4, 42.5)],
]
var t := 0.0
var out_dir := ""
var step := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://scenes/main.tscn")


func _look(p, pos: Vector3, at: Vector3) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	var to: Vector3 = at - (pos + Vector3(0, 1.6, 0))
	p.rotation.y = atan2(-to.x, -to.z)
	p.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


func _process(delta: float) -> bool:
	t += delta
	var game = root.get_node("/root/Game")
	game.cheats_used = true
	var p = game.player
	if p == null or not game.running or t < 3.0:
		return false
	p.invulnerable = 1.0
	game.to_spawn = 0
	for z in get_nodes_in_group("zombies"):
		z.queue_free()
	if step >= SHOTS.size():
		return true
	var s: Array = SHOTS[step]
	_look(p, s[1], s[2])
	if t > 3.6 + step * 0.8:
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("cineplex_%s.png" % s[0]))
		print("SHOT ", s[0])
		step += 1
	return false
