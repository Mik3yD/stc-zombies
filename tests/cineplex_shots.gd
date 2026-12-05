extends SceneTree
## Screenshots of the Cineplex's upper walkway, atrium and ground floor, to compare with Mikey's photos.
## Run windowed: godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/cineplex_shots.gd -- <output dir>
## World positions (stage 2 is built in world coordinates, south of the theatre; its ground floor is
## at y -5.5).
const SHOTS := [
	["1_from_alcove", Vector3(0.0, 0.1, 32.5), Vector3(0.0, 2.0, 50.0)],
	["2_east_along_walkway", Vector3(4.0, 0.1, 38.0), Vector3(25.0, 2.0, 45.0)],
	["3_west_end", Vector3(4.0, 0.1, 38.5), Vector3(-15.0, 2.0, 46.0)],
	["4_down_escalator_top", Vector3(10.5, 0.1, 43.5), Vector3(17.0, -2.0, 51.0)],
	["5_up_escalator_top", Vector3(-4.5, 0.1, 49.0), Vector3(-7.0, -3.0, 60.0)],
	["6_sculptures", Vector3(8.0, 0.1, 42.0), Vector3(6.0, 6.5, 62.0)],
	["7_east_end", Vector3(24.0, 0.1, 50.0), Vector3(34.0, 2.5, 52.0)],
	["8_across_atrium", Vector3(25.0, 0.1, 55.0), Vector3(0.0, 1.0, 70.0)],
	["9_west_wall", Vector3(-4.0, 0.1, 41.0), Vector3(-11.0, 1.5, 37.0)],
	["10_alcove_12", Vector3(30.0, 0.1, 55.5), Vector3(37.0, 1.4, 56.2)],
	["11_alcove_11", Vector3(27.0, 0.1, 49.0), Vector3(33.0, 1.4, 44.0)],
	["12_alcove_10", Vector3(18.5, 0.1, 42.5), Vector3(20.8, 1.4, 34.5)],
	["13_alcove_9", Vector3(10.5, 0.1, 39.0), Vector3(14.6, 1.4, 33.0)],
	["14_alcove_7", Vector3(-12.0, 0.1, 49.0), Vector3(-19.5, 1.4, 42.5)],
	["15_escalator_debris", Vector3(10.0, 0.1, 44.0), Vector3(13.6, 0.3, 47.0)],
	["16_ground_from_stairs", Vector3(-8.0, -5.4, 64.5), Vector3(5.0, -3.5, 62.0)],
	["17_concession", Vector3(-2.5, -5.4, 61.0), Vector3(6.0, -3.0, 63.0)],
	["18_front_doors", Vector3(0.0, -5.4, 66.0), Vector3(-12.0, -2.5, 73.5)],
	["19_box_office", Vector3(-3.0, -5.4, 69.0), Vector3(-3.0, -4.0, 76.0)],
	["20_auditoriums_1_3", Vector3(16.0, -5.4, 62.0), Vector3(22.0, -3.0, 72.0)],
	["21_auditoriums_4_6", Vector3(-4.0, -5.4, 67.0), Vector3(-19.0, -3.0, 61.5)],
	["22_arcade", Vector3(21.0, -5.4, 47.0), Vector3(33.0, -4.5, 51.0)],
	["23_mall_entrance", Vector3(19.0, -5.4, 63.0), Vector3(28.6, -4.0, 69.6)],
	["24_under_walkway", Vector3(-2.0, -5.4, 41.0), Vector3(15.0, -4.0, 38.0)],
	["25_atrium_from_ground", Vector3(17.0, -5.4, 61.0), Vector3(2.0, 3.0, 47.0)],
	["26_soda_island", Vector3(9.5, -5.4, 61.0), Vector3(14.0, -3.5, 50.0)],
	["27_mall_corridor", Vector3(29.0, -5.4, 70.0), Vector3(45.0, -4.0, 76.5)],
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
